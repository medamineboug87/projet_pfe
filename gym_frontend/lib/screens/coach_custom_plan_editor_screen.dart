// lib/screens/coach_custom_plan_editor_screen.dart
//
// Éditeur de plan d'entraînement personnalisé — vue coach.
// Le coach configure jour par jour : type de séance, muscles ciblés, durée.
// Le schedule construit est envoyé au backend via WorkoutPlanService.assignCustomPlan.

import 'package:flutter/material.dart';
import '../services/workout_plan_service.dart';
import '../theme/app_colors.dart';
import '../widgets/app_refresh_button.dart';

// ─────────────────────────────────────────────
// RÉFÉRENTIELS
// ─────────────────────────────────────────────

const List<String> _kDaysOfWeek = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

/// Types de séance proposés au coach. La valeur est envoyée brute au backend.
const List<_SessionTypeOption> _kSessionTypes = [
  _SessionTypeOption('REPOS', 'Repos', Icons.bedtime_rounded),
  _SessionTypeOption('UPPER', 'Haut du corps', Icons.accessibility_new_rounded),
  _SessionTypeOption('LOWER', 'Bas du corps', Icons.directions_walk_rounded),
  _SessionTypeOption('PUSH', 'Push (poussée)', Icons.arrow_forward_rounded),
  _SessionTypeOption('PULL', 'Pull (tirage)', Icons.arrow_back_rounded),
  _SessionTypeOption('LEGS', 'Jambes', Icons.directions_run_rounded),
  _SessionTypeOption('FULL BODY', 'Full body', Icons.fitness_center_rounded),
  _SessionTypeOption('CARDIO', 'Cardio', Icons.favorite_rounded),
];

/// Liste de muscles disponibles — alignée avec le catalogue admin.
const List<_MuscleGroup> _kMuscleGroups = [
  _MuscleGroup('Haut du corps', [
    'Pectoraux',
    'Dorsaux',
    'Épaules',
    'Biceps',
    'Triceps',
    'Trapèzes',
    'Abdominaux',
    'Lombaires',
  ]),
  _MuscleGroup('Bas du corps', [
    'Quadriceps',
    'Ischio-jambiers',
    'Fessiers',
    'Mollets',
    'Adducteurs',
    'Abducteurs',
  ]),
  _MuscleGroup('Cardio', [
    'Course',
    'Vélo',
    'Rameur',
    'Elliptique',
  ]),
];

/// Suggestions de muscles selon le type de séance — pour pré-remplir.
const Map<String, List<String>> _kDefaultMusclesByType = {
  'UPPER': [
    'Pectoraux',
    'Dorsaux',
    'Épaules',
    'Biceps',
    'Triceps',
  ],
  'LOWER': [
    'Quadriceps',
    'Ischio-jambiers',
    'Fessiers',
    'Mollets',
  ],
  'PUSH': ['Pectoraux', 'Épaules', 'Triceps'],
  'PULL': ['Dorsaux', 'Biceps', 'Trapèzes'],
  'LEGS': [
    'Quadriceps',
    'Ischio-jambiers',
    'Fessiers',
    'Mollets',
  ],
  'FULL BODY': [
    'Pectoraux',
    'Dorsaux',
    'Quadriceps',
  ],
  'CARDIO': ['Course'],
  'REPOS': [],
};

const Map<String, int> _kDefaultDurationByType = {
  'UPPER': 60,
  'LOWER': 60,
  'PUSH': 50,
  'PULL': 50,
  'LEGS': 60,
  'FULL BODY': 70,
  'CARDIO': 35,
  'REPOS': 0,
};

// ─────────────────────────────────────────────
// MODÈLE INTERNE
// ─────────────────────────────────────────────

class _DaySchedule {
  String type;
  Set<String> muscles;
  int durationMin;

  _DaySchedule({
    this.type = 'REPOS',
    Set<String>? muscles,
    this.durationMin = 0,
  }) : muscles = muscles ?? <String>{};

  bool get isRest => type == 'REPOS';
}

class _SessionTypeOption {
  final String value;
  final String label;
  final IconData icon;
  const _SessionTypeOption(this.value, this.label, this.icon);
}

class _MuscleGroup {
  final String label;
  final List<String> muscles;
  const _MuscleGroup(this.label, this.muscles);
}

// ─────────────────────────────────────────────
// ÉCRAN PRINCIPAL
// ─────────────────────────────────────────────

class CoachCustomPlanEditorScreen extends StatefulWidget {
  final int memberId;
  final String memberName;

  const CoachCustomPlanEditorScreen({
    super.key,
    required this.memberId,
    required this.memberName,
  });

  @override
  State<CoachCustomPlanEditorScreen> createState() =>
      _CoachCustomPlanEditorScreenState();
}

class _CoachCustomPlanEditorScreenState
    extends State<CoachCustomPlanEditorScreen> {
  final _planNameCtrl = TextEditingController(text: 'Plan personnalisé');
  final _notesCtrl = TextEditingController();

  late final Map<String, _DaySchedule> _schedule = {
    for (final d in _kDaysOfWeek) d: _DaySchedule(),
  };

  // Jour actuellement déplié (un seul à la fois pour garder l'écran lisible)
  String? _expandedDay;
  bool _saving = false;

  @override
  void dispose() {
    _planNameCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  void _resetSchedule() {
    _planNameCtrl.text = 'Plan personnalisé';
    _notesCtrl.clear();
    for (final day in _kDaysOfWeek) {
      _schedule[day] = _DaySchedule();
    }
    _expandedDay = null;
  }

  // ─────────────────────────────────────────────
  // ACTIONS
  // ─────────────────────────────────────────────

  void _setDayType(String day, String type) {
    setState(() {
      final d = _schedule[day]!;
      d.type = type;
      d.muscles = (_kDefaultMusclesByType[type] ?? const []).toSet();
      d.durationMin = _kDefaultDurationByType[type] ?? 0;
    });
  }

  void _toggleMuscle(String day, String muscle) {
    setState(() {
      final d = _schedule[day]!;
      if (d.muscles.contains(muscle)) {
        d.muscles.remove(muscle);
      } else {
        d.muscles.add(muscle);
      }
    });
  }

  Future<void> _assign() async {
    final name = _planNameCtrl.text.trim();
    if (name.isEmpty) {
      _showError('Donnez un nom à ce plan.');
      return;
    }

    final hasTrainingDay =
        _schedule.values.any((d) => !d.isRest && d.muscles.isNotEmpty);
    if (!hasTrainingDay) {
      _showError('Configurez au moins un jour d\'entraînement avec muscles.');
      return;
    }

    final scheduleJson = <String, Map<String, dynamic>>{};
    _schedule.forEach((day, d) {
      if (d.isRest) {
        scheduleJson[day] = {'type': 'REPOS', 'muscles': ''};
      } else {
        scheduleJson[day] = {
          'type': d.type,
          'muscles': d.muscles.join(' + '),
          'durationMin': d.durationMin,
        };
      }
    });

    setState(() => _saving = true);
    final ok = await WorkoutPlanService.assignCustomPlan(
      memberId: widget.memberId,
      displayName: name,
      schedule: scheduleJson,
      coachNotes: _notesCtrl.text.trim().isEmpty
          ? null
          : _notesCtrl.text.trim(),
    );
    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Plan personnalisé assigné au membre'),
          backgroundColor: AppColors.primary,
        ),
      );
      Navigator.pop(context, true);
    } else {
      _showError('Erreur lors de l\'assignation. Réessayez.');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.red),
    );
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final trainingDays =
        _schedule.values.where((d) => !d.isRest && d.muscles.isNotEmpty).length;
    final restDays = 7 - trainingDays;
    final totalMin = _schedule.values
        .where((d) => !d.isRest)
        .fold<int>(0, (sum, d) => sum + d.durationMin);

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        iconTheme: const IconThemeData(color: AppColors.text),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Plan personnalisé',
              style: TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w800,
                fontSize: 16,
              ),
            ),
            Text(
              'pour ${widget.memberName}',
              style: const TextStyle(
                color: AppColors.textSub,
                fontWeight: FontWeight.w500,
                fontSize: 12,
              ),
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(0.5),
          child: Divider(height: 0.5, color: AppColors.border),
        ),
        actions: [
          AppRefreshButton(
            color: AppColors.textSub,
            onPressed: () {
              setState(_resetSchedule);
            },
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          _buildPlanNameField(),
          const SizedBox(height: 14),
          _buildPreviewCard(trainingDays, restDays, totalMin),
          const SizedBox(height: 14),
          ..._kDaysOfWeek.map(_buildDayCard),
          const SizedBox(height: 14),
          _buildNotesField(),
          const SizedBox(height: 18),
          _buildSubmitButton(),
        ],
      ),
    );
  }

  // ── Champ : nom du plan ──────────────────────
  Widget _buildPlanNameField() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.edit_rounded, color: AppColors.primary, size: 18),
              SizedBox(width: 8),
              Text(
                'Nom du plan',
                style: TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _planNameCtrl,
            decoration: InputDecoration(
              hintText: 'Ex : Plan prise de masse',
              filled: true,
              fillColor: AppColors.surface2,
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            ),
          ),
        ],
      ),
    );
  }

  // ── Aperçu live (X jours, Y repos, Z min) ────
  Widget _buildPreviewCard(int trainingDays, int restDays, int totalMin) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primaryLight, AppColors.surface],
        ),
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        border: Border.all(color: AppColors.primary.withValues(alpha: 0.3)),
      ),
      child: Row(
        children: [
          _statBox('🏋️', '$trainingDays', 'Entraînement'),
          const SizedBox(width: 8),
          _statBox('💤', '$restDays', 'Repos'),
          const SizedBox(width: 8),
          _statBox('⏱️', '${totalMin}', 'Min/semaine'),
        ],
      ),
    );
  }

  Widget _statBox(String emoji, String value, String label) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 18)),
            const SizedBox(height: 4),
            Text(
              value,
              style: const TextStyle(
                color: AppColors.text,
                fontWeight: FontWeight.w900,
                fontSize: 18,
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSub,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }

  // ── Une carte par jour de la semaine ────────
  Widget _buildDayCard(String day) {
    final d = _schedule[day]!;
    final isExpanded = _expandedDay == day;
    final typeLabel = _kSessionTypes
        .firstWhere(
          (t) => t.value == d.type,
          orElse: () => _kSessionTypes.first,
        )
        .label;

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        border: Border.all(
          color: isExpanded
              ? AppColors.primary.withValues(alpha: 0.5)
              : AppColors.border,
          width: isExpanded ? 1.5 : 1,
        ),
      ),
      child: Column(
        children: [
          // ── En-tête (cliquable pour déplier/replier) ──
          InkWell(
            borderRadius: BorderRadius.circular(AppColors.radiusMd),
            onTap: () => setState(() {
              _expandedDay = isExpanded ? null : day;
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: d.isRest
                          ? AppColors.surface2
                          : AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      d.isRest
                          ? Icons.bedtime_rounded
                          : Icons.fitness_center_rounded,
                      color:
                          d.isRest ? AppColors.textSub : AppColors.primary,
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          day,
                          style: const TextStyle(
                            color: AppColors.text,
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          d.isRest
                              ? 'Repos'
                              : '$typeLabel · ${d.muscles.length} muscle(s) · ${d.durationMin} min',
                          style: TextStyle(
                            color: d.isRest
                                ? AppColors.textSub
                                : AppColors.primaryDark,
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded
                        ? Icons.expand_less_rounded
                        : Icons.expand_more_rounded,
                    color: AppColors.textSub,
                  ),
                ],
              ),
            ),
          ),
          // ── Contenu déplié ──
          if (isExpanded) ...[
            const Divider(height: 1, color: AppColors.border),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Type de séance',
                    style: TextStyle(
                      color: AppColors.textSub,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _buildTypeChips(day, d),
                  if (!d.isRest) ...[
                    const SizedBox(height: 16),
                    const Text(
                      'Muscles ciblés',
                      style: TextStyle(
                        color: AppColors.textSub,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _buildMusclesPicker(day, d),
                    const SizedBox(height: 16),
                    const Text(
                      'Durée recommandée',
                      style: TextStyle(
                        color: AppColors.textSub,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    _buildDurationSlider(day, d),
                  ],
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildTypeChips(String day, _DaySchedule d) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: _kSessionTypes.map((t) {
        final isSelected = d.type == t.value;
        return GestureDetector(
          onTap: () => _setDayType(day, t.value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 120),
            padding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: isSelected
                  ? AppColors.primary.withValues(alpha: 0.12)
                  : AppColors.surface2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isSelected
                    ? AppColors.primary.withValues(alpha: 0.5)
                    : AppColors.border,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  t.icon,
                  size: 14,
                  color: isSelected
                      ? AppColors.primary
                      : AppColors.textSub,
                ),
                const SizedBox(width: 6),
                Text(
                  t.label,
                  style: TextStyle(
                    color: isSelected
                        ? AppColors.primary
                        : AppColors.textSub,
                    fontSize: 12,
                    fontWeight:
                        isSelected ? FontWeight.w800 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildMusclesPicker(String day, _DaySchedule d) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: _kMuscleGroups.map((group) {
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                group.label,
                style: const TextStyle(
                  color: AppColors.textSub,
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: group.muscles.map((m) {
                  final isSelected = d.muscles.contains(m);
                  return GestureDetector(
                    onTap: () => _toggleMuscle(day, m),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? AppColors.primary.withValues(alpha: 0.12)
                            : AppColors.surface2,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? AppColors.primary.withValues(alpha: 0.5)
                              : AppColors.border,
                          width: isSelected ? 1.4 : 1,
                        ),
                      ),
                      child: Text(
                        m,
                        style: TextStyle(
                          color: isSelected
                              ? AppColors.primary
                              : AppColors.textSub,
                          fontSize: 11,
                          fontWeight: isSelected
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildDurationSlider(String day, _DaySchedule d) {
    return Row(
      children: [
        Expanded(
          child: SliderTheme(
            data: const SliderThemeData(
              activeTrackColor: AppColors.primary,
              inactiveTrackColor: AppColors.border,
              thumbColor: AppColors.primary,
              trackHeight: 3,
            ),
            child: Slider(
              value: d.durationMin.toDouble().clamp(15, 120),
              min: 15,
              max: 120,
              divisions: 21,
              onChanged: (v) => setState(() {
                _schedule[day]!.durationMin = v.round();
              }),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.primaryLight,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            '${d.durationMin} min',
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w900,
              fontSize: 12,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildNotesField() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.message_rounded, color: AppColors.primary, size: 18),
              SizedBox(width: 8),
              Text(
                'Message au membre (optionnel)',
                style: TextStyle(
                  color: AppColors.text,
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _notesCtrl,
            maxLines: 3,
            decoration: InputDecoration(
              hintText:
                  'Ex : Échauffe-toi 10 min avant chaque séance, augmente progressivement les charges…',
              hintStyle:
                  const TextStyle(color: AppColors.hint, fontSize: 12),
              filled: true,
              fillColor: AppColors.surface2,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide.none,
              ),
              contentPadding: const EdgeInsets.all(12),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: _saving ? null : _assign,
        icon: _saving
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.white,
                ),
              )
            : const Icon(Icons.check_rounded),
        label: Text(_saving ? 'Assignation…' : 'Assigner ce plan au membre'),
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(vertical: 14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          elevation: 0,
        ),
      ),
    );
  }
}
