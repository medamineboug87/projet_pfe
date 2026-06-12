// lib/screens/unified_profile_screen.dart
//
// Remplace ProfileScreen + AIProfileScreen par un seul écran à 3 onglets :
//   Onglet 1 — "Mes infos"    → identité du compte (lecture seule, gérée par la salle)
//   Onglet 2 — "Objectif"     → goal, niveau, expérience, alimentation, hydratation
//   Onglet 3 — "Antécédents"  → sommeil habituel, douleurs chroniques, médical

import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import '../services/member_service.dart';
import '../services/auth_service.dart';
import '../services/exercise_library_service.dart';
import '../config/api_config.dart';
import '../providers/member_provider.dart';
import '../utils/feedback_constants.dart';
import '../widgets/app_refresh_button.dart';

// ─── Design tokens (cohérents avec le reste de l'app) ───
const Color _kBg = Color(0xFFF4F6FA);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kSurf2 = Color(0xFFEEF1F8);
const Color _kGreen = Color(0xFF00897B);
const Color _kGreenL = Color(0xFFE0F2F1);
const Color _kGreenD = Color(0xFF00695C);
const Color _kOrange = Color(0xFFF57C00);
const Color _kRed = Color(0xFFE53935);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

// ─── Données statiques ───
const List<Map<String, String>> _kGoals = [
  {'value': 'WEIGHT_LOSS', 'label': 'Perte de poids', 'emoji': '🏃'},
  {'value': 'MUSCLE_GAIN', 'label': 'Prise de masse', 'emoji': '💪'},
  {'value': 'ENDURANCE', 'label': 'Endurance', 'emoji': '🚴'},
  {'value': 'TONING', 'label': 'Tonification', 'emoji': '✨'},
  {'value': 'GENERAL_FITNESS', 'label': 'Bien-être général', 'emoji': '💚'},
  {'value': 'REHABILITATION', 'label': 'Rééducation', 'emoji': '🩺'},
  {'value': 'PERFORMANCE', 'label': 'Performance sportive', 'emoji': '🏆'},
];

const List<Map<String, String>> _kLevels = [
  {'value': 'BEGINNER', 'label': 'Débutant', 'sub': '< 1 an'},
  {'value': 'INTERMEDIATE', 'label': 'Intermédiaire', 'sub': '1 à 3 ans'},
  {'value': 'ADVANCED', 'label': 'Avancé', 'sub': '3 à 5 ans'},
  {'value': 'ATHLETE', 'label': 'Athlète', 'sub': '5+ ans'},
];

const List<Map<String, String>> _kPainZones = [
  {'value': 'NONE', 'label': 'Aucune'},
  {'value': 'NECK', 'label': 'Nuque / Cou'},
  {'value': 'LOWER_BACK', 'label': 'Bas du dos'},
  {'value': 'UPPER_BACK', 'label': 'Haut du dos'},
  {'value': 'LEFT_SHOULDER', 'label': 'Épaule gauche'},
  {'value': 'RIGHT_SHOULDER', 'label': 'Épaule droite'},
  {'value': 'LEFT_KNEE', 'label': 'Genou gauche'},
  {'value': 'RIGHT_KNEE', 'label': 'Genou droit'},
  {'value': 'LEFT_ANKLE', 'label': 'Cheville gauche'},
  {'value': 'RIGHT_ANKLE', 'label': 'Cheville droite'},
  {'value': 'LEFT_HIP', 'label': 'Hanche gauche'},
  {'value': 'RIGHT_HIP', 'label': 'Hanche droite'},
  {'value': 'WRISTS', 'label': 'Poignets'},
];

const List<Map<String, String>> _kMedicalConditions = [
  {'value': 'NONE', 'label': 'Aucune'},
  {'value': 'DIABETES', 'label': 'Diabète'},
  {'value': 'HYPERTENSION', 'label': 'Hypertension'},
  {'value': 'ASTHMA', 'label': 'Asthme'},
  {'value': 'HEART_DISEASE', 'label': 'Maladie cardiaque'},
  {'value': 'ARTHRITIS', 'label': 'Arthrose / Arthrite'},
  {'value': 'HERNIATED_DISC', 'label': 'Hernie discale'},
  {'value': 'OBESITY', 'label': 'Obésité sévère'},
];

/// Cache local d'un exercice interdit (pour affichage rapide).
class _ForbiddenExerciseLabel {
  final int id;
  final String name;
  final String muscleName;

  const _ForbiddenExerciseLabel({
    required this.id,
    required this.name,
    required this.muscleName,
  });
}

// ════════════════════════════════════════════════════════════
// ÉCRAN PRINCIPAL
// ════════════════════════════════════════════════════════════

class UnifiedProfileScreen extends ConsumerStatefulWidget {
  final int memberId;
  const UnifiedProfileScreen({super.key, required this.memberId});

  @override
  ConsumerState<UnifiedProfileScreen> createState() =>
      _UnifiedProfileScreenState();
}

class _UnifiedProfileScreenState extends ConsumerState<UnifiedProfileScreen>
    with TickerProviderStateMixin {
  late TabController _tabCtrl;

  bool _isLoading = true;
  bool _isSaving = false;

  // ── Onglet 1 : données membres (âge, poids, taille, email, téléphone) ──
  // Nom et genre : lecture seule
  String _fullName = '';
  String _gender = '';
  String _registrationDate = '';

  final _ageCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();
  final _heightCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  // ── Onglet 2 : objectif & niveau ──
  String _primaryGoal = 'GENERAL_FITNESS';
  String _fitnessLevel = 'BEGINNER';

  // ── Onglet 3 : antécédents ──
  String _sleepBand = 'SLEEP_7_8';
  Set<String> _painZones = {'NONE'};
  Set<String> _currentInjuryZones = {'NONE'};
  Set<String> _medicalConditionCodes = {'NONE'};
  Set<int> _forbiddenExerciseIds = {};
  // Cache des libellés pour afficher les exercices sélectionnés sans
  // re-fetcher la BD à chaque rebuild.
  Map<int, _ForbiddenExerciseLabel> _forbiddenExerciseLabels = {};

  @override
  void initState() {
    super.initState();
    _tabCtrl = TabController(length: 3, vsync: this);
    _loadAll();
  }

  @override
  void dispose() {
    _tabCtrl.dispose();
    _ageCtrl.dispose();
    _weightCtrl.dispose();
    _heightCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  // ─────────────────────────────────────────────
  // CHARGEMENT
  // ─────────────────────────────────────────────

  Future<Map<String, String>> _headers() async {
    final token = await AuthService.getToken();
    return {
      'Content-Type': 'application/json',
      'Authorization': 'Bearer $token',
    };
  }

  Future<void> _loadAll() async {
    setState(() => _isLoading = true);
    await Future.wait([_loadMemberProfile(), _loadAIProfile()]);
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _loadMemberProfile() async {
    final data = await MemberService.getMemberProfile(widget.memberId);
    if (data != null && mounted) {
      setState(() {
        _fullName = data['fullName'] ?? '';
        _gender = data['gender'] ?? '';
        _registrationDate = data['registrationDate'] ?? '';
        _ageCtrl.text = data['age']?.toString() ?? '';
        _weightCtrl.text = data['weight']?.toString() ?? '';
        _heightCtrl.text = data['height']?.toString() ?? '';
        _emailCtrl.text = data['email'] ?? '';
        _phoneCtrl.text = data['phone'] ?? '';
      });
    }
  }

  Future<void> _loadAIProfile() async {
    try {
      final r = await http
          .get(
            Uri.parse(
              '${ApiConfig.baseUrl}/members/${widget.memberId}/ai-profile',
            ),
            headers: await _headers(),
          )
          .timeout(const Duration(seconds: 10));

      if (r.statusCode == 200 && mounted) {
        final data = jsonDecode(r.body) as Map<String, dynamic>;
        setState(() {
          _primaryGoal = data['primaryGoal'] ?? 'GENERAL_FITNESS';
          _fitnessLevel = data['selfDeclaredLevel'] ?? 'BEGINNER';
          final sleepH = (data['avgSleepHours'] as num?)?.toDouble() ?? 7.5;
          _sleepBand = FeedbackConstants.sleepBandFromHours(sleepH);

          _painZones = _parseCsvSet(data['chronicPainZones']);
          _currentInjuryZones = _parseCsvSet(data['currentInjuries']);
          _medicalConditionCodes = _parseCsvSet(data['medicalConditions']);

          final ids = (data['forbiddenExerciseIds'] as String?)
                  ?.split(',')
                  .map((s) => int.tryParse(s.trim()))
                  .whereType<int>()
                  .toSet() ??
              {};
          _forbiddenExerciseIds = ids;

          final exos =
              (data['forbiddenExercises'] as List?)?.cast<Map>() ?? [];
          _forbiddenExerciseLabels = {
            for (final e in exos)
              if (e['id'] is int)
                e['id'] as int: _ForbiddenExerciseLabel(
                  id: e['id'] as int,
                  name: e['name']?.toString() ?? '',
                  muscleName: e['muscleName']?.toString() ?? '',
                ),
          };
        });
      }
    } catch (_) {}
  }

  // ─────────────────────────────────────────────
  // SAUVEGARDE
  // ─────────────────────────────────────────────

  Future<void> _saveAll() async {
    setState(() => _isSaving = true);

    final painZones = _csvFromSet(_painZones);
    final currentInjuries = _csvFromSet(_currentInjuryZones);
    final medicalConditions = _csvFromSet(_medicalConditionCodes);
    final forbiddenIds = _forbiddenExerciseIds.isEmpty
        ? ''
        : _forbiddenExerciseIds.map((i) => i.toString()).join(',');

    // Mes infos : lecture seule — pas de mise à jour Member ici (admin / inscription).
    await Future.wait([
      http
          .put(
            Uri.parse(
              '${ApiConfig.baseUrl}/members/${widget.memberId}/ai-profile',
            ),
            headers: await _headers(),
            body: jsonEncode({
              'primaryGoal': _primaryGoal,
              'selfDeclaredLevel': _fitnessLevel,
              'avgSleepHours': FeedbackConstants.hoursFromSleepBand(_sleepBand),
              'chronicPainZones': painZones,
              'chronicPainIntensity':
                  painZones == 'NONE' ? 0 : 3,
              'medicalConditions': medicalConditions,
              'currentInjuries': currentInjuries,
              'forbiddenExerciseIds': forbiddenIds,
            }),
          )
          .timeout(const Duration(seconds: 15)),
    ]);

    if (!mounted) return;
    setState(() => _isSaving = false);

    ref.invalidate(memberProvider(widget.memberId));
    ref.invalidate(memberProfileProvider(widget.memberId));

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Row(
          children: [
            Icon(Icons.check_circle_rounded, color: Colors.white, size: 18),
            SizedBox(width: 8),
            Text(
              'Profil mis à jour !',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ],
        ),
        backgroundColor: _kGreen,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // BUILD
  // ─────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        title: const Text(
          'Mon profil',
          style: TextStyle(color: _kText, fontWeight: FontWeight.w800),
        ),
        backgroundColor: _kSurface,
        iconTheme: const IconThemeData(color: _kText),
        elevation: 0,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(49),
          child: Column(
            children: [
              const Divider(height: 1, color: _kBorder),
              TabBar(
                controller: _tabCtrl,
                indicatorColor: _kGreen,
                indicatorWeight: 2,
                labelColor: _kGreen,
                unselectedLabelColor: _kTextSub,
                labelStyle: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
                unselectedLabelStyle: const TextStyle(fontSize: 12),
                tabs: const [
                  Tab(
                    icon: Icon(Icons.person_rounded, size: 18),
                    text: 'Mes infos',
                  ),
                  Tab(
                    icon: Icon(Icons.flag_rounded, size: 18),
                    text: 'Objectif',
                  ),
                  Tab(
                    icon: Icon(Icons.health_and_safety_rounded, size: 18),
                    text: 'Antécédents',
                  ),
                ],
              ),
            ],
          ),
        ),
        actions: [
          AppRefreshButton(color: _kTextSub, onPressed: _loadAll),
          if (!_isLoading)
            Padding(
              padding: const EdgeInsets.only(right: 10),
              child: _isSaving
                  ? const Padding(
                      padding: EdgeInsets.all(14),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          color: _kGreen,
                          strokeWidth: 2,
                        ),
                      ),
                    )
                  : TextButton.icon(
                      onPressed: _saveAll,
                      icon: const Icon(
                        Icons.save_rounded,
                        color: _kGreen,
                        size: 18,
                      ),
                      label: const Text(
                        'Sauvegarder',
                        style: TextStyle(
                          color: _kGreen,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _kGreen))
          : TabBarView(
              controller: _tabCtrl,
              children: [_buildInfoTab(), _buildGoalTab(), _buildHealthTab()],
            ),
      bottomNavigationBar: _isLoading
          ? null
          : SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: SizedBox(
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _isSaving ? null : _saveAll,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                        : const Icon(
                            Icons.save_rounded,
                            color: Colors.white,
                            size: 20,
                          ),
                    label: Text(
                      _isSaving ? 'Sauvegarde...' : 'Sauvegarder le profil',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kGreen,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ),
            ),
    );
  }

  // ════════════════════════════════════════════════════════════
  // ONGLET 1 — MES INFOS
  // ════════════════════════════════════════════════════════════

  Widget _buildInfoTab() {
    final initials = _fullName.trim().isEmpty
        ? '?'
        : _fullName
              .trim()
              .split(' ')
              .map((w) => w.isEmpty ? '' : w[0].toUpperCase())
              .take(2)
              .join();

    final genderLabel = _gender == 'MALE'
        ? 'Homme'
        : _gender == 'FEMALE'
        ? 'Femme'
        : _gender;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
      children: [
        // ── Avatar + identité (lecture seule) ──
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _kBorder),
          ),
          child: Row(
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [_kGreen, _kGreenD],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Center(
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _fullName.isEmpty ? '—' : _fullName,
                      style: const TextStyle(
                        color: _kText,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (genderLabel.isNotEmpty)
                      _infoChip(
                        genderLabel == 'Homme'
                            ? Icons.male_rounded
                            : Icons.female_rounded,
                        genderLabel,
                      ),
                    if (_registrationDate.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      _infoChip(
                        Icons.calendar_today_rounded,
                        'Membre depuis $_registrationDate',
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // ── Données compte (lecture seule) ──
        Container(
          decoration: BoxDecoration(
            color: _kSurface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _kBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeader(
                'Informations du compte',
                Icons.lock_outline_rounded,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Text(
                  'Ces données sont enregistrées à l\'inscription ou mises à jour par la réception. '
                  'Pour toute correction, contactez le support.',
                  style: TextStyle(
                    color: _kTextSub.withValues(alpha: 0.9),
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ),
              const Divider(height: 1, color: _kBorder),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _readOnlyInfoTile(
                            'Âge',
                            _ageCtrl.text.isEmpty ? '—' : '${_ageCtrl.text} ans',
                            Icons.cake_rounded,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _readOnlyInfoTile(
                            'Poids',
                            _weightCtrl.text.isEmpty
                                ? '—'
                                : '${_weightCtrl.text} kg',
                            Icons.monitor_weight_rounded,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _readOnlyInfoTile(
                            'Taille',
                            _heightCtrl.text.isEmpty
                                ? '—'
                                : '${_heightCtrl.text} cm',
                            Icons.height_rounded,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _readOnlyInfoTile(
                      'Email',
                      _emailCtrl.text.isEmpty ? '—' : _emailCtrl.text,
                      Icons.email_rounded,
                    ),
                    const SizedBox(height: 12),
                    _readOnlyInfoTile(
                      'Téléphone',
                      _phoneCtrl.text.isEmpty ? '—' : _phoneCtrl.text,
                      Icons.phone_rounded,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════
  // ONGLET 2 — OBJECTIF & NIVEAU
  // ════════════════════════════════════════════════════════════

  Widget _buildGoalTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
      children: [
        // Objectif principal
        _card(
          icon: Icons.flag_rounded,
          title: 'Objectif principal',
          child: Column(
            children: _kGoals.map((g) {
              final selected = _primaryGoal == g['value'];
              return _selectRow(
                emoji: g['emoji']!,
                label: g['label']!,
                selected: selected,
                onTap: () => setState(() => _primaryGoal = g['value']!),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 14),

        // Niveau
        _card(
          icon: Icons.bar_chart_rounded,
          title: 'Mon niveau',
          child: Column(
            children: _kLevels.map((l) {
              final selected = _fitnessLevel == l['value'];
              return _levelRow(
                label: l['label']!,
                sub: l['sub']!,
                value: l['value']!,
                selected: selected,
                onTap: () => setState(() => _fitnessLevel = l['value']!),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  // ════════════════════════════════════════════════════════════
  // ONGLET 3 — ANTÉCÉDENTS
  // ════════════════════════════════════════════════════════════

  Widget _buildHealthTab() {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 100),
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _kGreenL,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: _kGreen.withValues(alpha: 0.3)),
          ),
          child: const Text(
            'Ces informations sont stables (blessures, sommeil habituel). '
            'Le ressenti du jour et la douleur après chaque séance se saisissent lors de l\'entraînement.',
            style: TextStyle(color: _kText, fontSize: 12, height: 1.45),
          ),
        ),
        const SizedBox(height: 14),

        _card(
          icon: Icons.nightlight_rounded,
          title: 'Sommeil habituel',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'En général, je dors…',
                style: TextStyle(color: _kTextSub, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: FeedbackConstants.sleepBands.map((band) {
                  final id = band['id'] as String;
                  final selected = _sleepBand == id;
                  return GestureDetector(
                    onTap: () => setState(() => _sleepBand = id),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? _kGreen.withValues(alpha: 0.12)
                            : _kSurf2,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: selected ? _kGreen : _kBorder,
                          width: selected ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        band['label'] as String,
                        style: TextStyle(
                          color: selected ? _kGreen : _kTextSub,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        _card(
          icon: Icons.location_on_rounded,
          title: 'Douleurs chroniques connues',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _kPainZones.map((zone) {
                  final isSelected = _painZones.contains(zone['value']);
                  final isNone = zone['value'] == 'NONE';
                  final color = isNone ? _kGreen : _kRed;
                  return GestureDetector(
                    onTap: () => setState(() {
                      if (isNone) {
                        _painZones = {'NONE'};
                      } else {
                        _painZones.remove('NONE');
                        if (isSelected)
                          _painZones.remove(zone['value']);
                        else
                          _painZones.add(zone['value']!);
                        if (_painZones.isEmpty) _painZones = {'NONE'};
                      }
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? color.withValues(alpha: 0.12)
                            : _kSurf2,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isSelected
                              ? color.withValues(alpha: 0.5)
                              : _kBorder,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Text(
                        zone['label']!,
                        style: TextStyle(
                          color: isSelected ? color : _kTextSub,
                          fontSize: 12,
                          fontWeight: isSelected
                              ? FontWeight.w700
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // ── Blessures actuelles ──
        _card(
          icon: Icons.healing_rounded,
          title: 'Blessures actuelles',
          child: _zoneChips(
            zones: _kPainZones,
            selected: _currentInjuryZones,
            onChanged: (s) => setState(() => _currentInjuryZones = s),
            activeColor: _kRed,
            helper: 'Sélectionnez les zones actuellement blessées.',
          ),
        ),
        const SizedBox(height: 14),

        // ── Conditions médicales ──
        _card(
          icon: Icons.medical_services_rounded,
          title: 'Conditions médicales',
          child: _zoneChips(
            zones: _kMedicalConditions,
            selected: _medicalConditionCodes,
            onChanged: (s) => setState(() => _medicalConditionCodes = s),
            activeColor: _kOrange,
            helper:
                'Cochez vos conditions médicales connues — l\'IA et le coach en tiendront compte.',
          ),
        ),
        const SizedBox(height: 14),

        // ── Exercices à éviter ──
        _card(
          icon: Icons.block_rounded,
          title: 'Exercices à éviter',
          child: _forbiddenExercisesPicker(),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // WIDGETS HELPERS
  // ─────────────────────────────────────────────

  /// Carte section unifiée — une seule couleur verte pour l'icône
  Widget _card({
    required IconData icon,
    required String title,
    required Widget child,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _kBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeader(title, icon),
          const Divider(height: 1, color: _kBorder),
          Padding(padding: const EdgeInsets.all(16), child: child),
        ],
      ),
    );
  }

  Widget _sectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: _kGreen.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: _kGreen, size: 16),
          ),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(
              color: _kText,
              fontWeight: FontWeight.w800,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _readOnlyInfoTile(String label, String value, IconData icon) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: _kSurf2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _kBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: _kTextSub, size: 18),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(color: _kTextSub, fontSize: 11),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                    color: _kText,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  InputDecoration _inputDeco(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      labelStyle: const TextStyle(color: _kTextSub, fontSize: 12),
      prefixIcon: Icon(icon, color: _kGreen, size: 18),
      filled: true,
      fillColor: _kSurf2,
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _kBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _kBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: _kGreen, width: 1.5),
      ),
    );
  }

  Widget _statusPill(String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _infoChip(IconData icon, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: _kTextSub),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(color: _kTextSub, fontSize: 12)),
      ],
    );
  }

  Widget _circleBtn(IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.10),
          shape: BoxShape.circle,
          border: Border.all(color: color.withValues(alpha: 0.3)),
        ),
        child: Icon(icon, color: color, size: 22),
      ),
    );
  }

  Widget _greenSlider({
    required double value,
    required double min,
    required double max,
    required int divisions,
    required ValueChanged<double> onChanged,
  }) {
    return SliderTheme(
      data: const SliderThemeData(
        activeTrackColor: _kGreen,
        inactiveTrackColor: _kBorder,
        thumbColor: _kGreen,
        trackHeight: 4,
      ),
      child: Slider(
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
      ),
    );
  }

  /// Ligne de sélection (objectif) avec emoji
  Widget _selectRow({
    required String emoji,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? _kGreen.withValues(alpha: 0.09) : _kSurf2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _kGreen.withValues(alpha: 0.5) : _kBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Text(emoji, style: const TextStyle(fontSize: 20)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  color: selected ? _kGreen : _kText,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.normal,
                  fontSize: 14,
                ),
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: _kGreen, size: 20),
          ],
        ),
      ),
    );
  }

  /// Ligne de sélection (niveau) avec point coloré
  Widget _levelRow({
    required String label,
    required String sub,
    required String value,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final color = switch (value) {
      'BEGINNER' => _kGreen,
      'INTERMEDIATE' => const Color(0xFF0288D1),
      'ADVANCED' => _kOrange,
      _ => _kRed,
    };
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: selected ? _kGreen.withValues(alpha: 0.09) : _kSurf2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: selected ? _kGreen.withValues(alpha: 0.5) : _kBorder,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: selected ? _kGreen : _kText,
                      fontWeight: selected
                          ? FontWeight.w700
                          : FontWeight.normal,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    sub,
                    style: const TextStyle(color: _kTextSub, fontSize: 11),
                  ),
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded, color: _kGreen, size: 20),
          ],
        ),
      ),
    );
  }

  // ─────────────────────────────────────────────
  // CHIPS GÉNÉRIQUES (zones, conditions, etc.)
  // ─────────────────────────────────────────────

  Widget _zoneChips({
    required List<Map<String, String>> zones,
    required Set<String> selected,
    required ValueChanged<Set<String>> onChanged,
    required Color activeColor,
    String? helper,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (helper != null) ...[
          Text(
            helper,
            style: const TextStyle(color: _kTextSub, fontSize: 11),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: zones.map((zone) {
            final isSelected = selected.contains(zone['value']);
            final isNone = zone['value'] == 'NONE';
            final color = isNone ? _kGreen : activeColor;
            return GestureDetector(
              onTap: () {
                final next = Set<String>.from(selected);
                if (isNone) {
                  next
                    ..clear()
                    ..add('NONE');
                } else {
                  next.remove('NONE');
                  if (isSelected) {
                    next.remove(zone['value']);
                  } else {
                    next.add(zone['value']!);
                  }
                  if (next.isEmpty) next.add('NONE');
                }
                onChanged(next);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 120),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 7,
                ),
                decoration: BoxDecoration(
                  color: isSelected ? color.withValues(alpha: 0.12) : _kSurf2,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: isSelected
                        ? color.withValues(alpha: 0.5)
                        : _kBorder,
                    width: isSelected ? 1.5 : 1,
                  ),
                ),
                child: Text(
                  zone['label']!,
                  style: TextStyle(
                    color: isSelected ? color : _kTextSub,
                    fontSize: 12,
                    fontWeight:
                        isSelected ? FontWeight.w700 : FontWeight.normal,
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  // ─────────────────────────────────────────────
  // EXERCICES INTERDITS — sélecteur depuis BDD admin
  // ─────────────────────────────────────────────

  Widget _forbiddenExercisesPicker() {
    final selected = _forbiddenExerciseIds
        .map((id) => _forbiddenExerciseLabels[id])
        .whereType<_ForbiddenExerciseLabel>()
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Choisissez les exercices à éviter dans le catalogue de la salle '
          '— ils seront masqués lors du démarrage d\'une séance.',
          style: TextStyle(color: _kTextSub, fontSize: 11),
        ),
        const SizedBox(height: 10),
        if (selected.isNotEmpty) ...[
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: selected.map((e) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: _kRed.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _kRed.withValues(alpha: 0.35)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      e.name,
                      style: const TextStyle(
                        color: _kRed,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(width: 6),
                    GestureDetector(
                      onTap: () => setState(() {
                        _forbiddenExerciseIds.remove(e.id);
                      }),
                      child: const Icon(
                        Icons.close_rounded,
                        size: 14,
                        color: _kRed,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: _openExercisePickerSheet,
          icon: const Icon(Icons.fitness_center_rounded, size: 16),
          label: Text(
            selected.isEmpty
                ? 'Sélectionner des exercices à éviter'
                : 'Modifier la sélection (${selected.length})',
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: _kGreen,
            side: const BorderSide(color: _kGreen),
            padding: const EdgeInsets.symmetric(
              horizontal: 16,
              vertical: 10,
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openExercisePickerSheet() async {
    final result = await showModalBottomSheet<Set<int>>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ForbiddenExercisesSheet(
        initialSelected: _forbiddenExerciseIds,
      ),
    );

    if (result == null) return;

    // Recharger les libellés pour les nouveaux IDs sélectionnés
    final allExercises = await ExerciseLibraryService.getAllExercises();
    if (!mounted) return;

    setState(() {
      _forbiddenExerciseIds = result;
      _forbiddenExerciseLabels = {
        for (final e in allExercises)
          if (e['id'] is int && result.contains(e['id']))
            e['id'] as int: _ForbiddenExerciseLabel(
              id: e['id'] as int,
              name: e['name']?.toString() ?? '',
              muscleName: e['muscleName']?.toString() ?? '',
            ),
      };
    });
  }

  // ─────────────────────────────────────────────
  // CSV ↔ Set helpers
  // ─────────────────────────────────────────────

  Set<String> _parseCsvSet(dynamic raw) {
    final s = raw?.toString() ?? '';
    if (s.isEmpty) return {'NONE'};
    final parts = s.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty);
    final out = parts.toSet();
    if (out.isEmpty) return {'NONE'};
    return out;
  }

  String _csvFromSet(Set<String> s) {
    if (s.isEmpty || s.contains('NONE')) return 'NONE';
    return s.where((v) => v != 'NONE').join(',');
  }
}

// ════════════════════════════════════════════════════════════
// BOTTOM SHEET — sélection multi-exercices depuis le catalogue
// ════════════════════════════════════════════════════════════

class _ForbiddenExercisesSheet extends StatefulWidget {
  final Set<int> initialSelected;

  const _ForbiddenExercisesSheet({required this.initialSelected});

  @override
  State<_ForbiddenExercisesSheet> createState() =>
      _ForbiddenExercisesSheetState();
}

class _ForbiddenExercisesSheetState extends State<_ForbiddenExercisesSheet> {
  late Set<int> _selected;
  List<Map<String, dynamic>> _all = [];
  bool _loading = true;
  String _query = '';

  @override
  void initState() {
    super.initState();
    _selected = Set.from(widget.initialSelected);
    _load();
  }

  Future<void> _load() async {
    final list = await ExerciseLibraryService.getAllExercises();
    if (!mounted) return;
    setState(() {
      _all = list;
      _loading = false;
    });
  }

  List<Map<String, dynamic>> get _filtered {
    if (_query.isEmpty) return _all;
    final q = _query.toLowerCase();
    return _all.where((e) {
      final name = e['name']?.toString().toLowerCase() ?? '';
      final muscle = e['muscleName']?.toString().toLowerCase() ?? '';
      return name.contains(q) || muscle.contains(q);
    }).toList();
  }

  Map<String, List<Map<String, dynamic>>> get _grouped {
    final map = <String, List<Map<String, dynamic>>>{};
    for (final e in _filtered) {
      final muscle = e['muscleName']?.toString() ?? 'Autre';
      map.putIfAbsent(muscle, () => []).add(e);
    }
    return map;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: _kSurface,
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      child: Column(
        children: [
          Container(
            margin: const EdgeInsets.only(top: 10, bottom: 4),
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: _kBorder,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: _kRed.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(Icons.block_rounded, color: _kRed, size: 18),
                ),
                const SizedBox(width: 10),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Exercices à éviter',
                        style: TextStyle(
                          color: _kText,
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      Text(
                        'Cochez les exercices à exclure de vos séances',
                        style: TextStyle(color: _kTextSub, fontSize: 11),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded, color: _kTextSub),
                ),
              ],
            ),
          ),
          // Search
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(
                hintText: 'Rechercher un exercice…',
                hintStyle:
                    const TextStyle(color: _kTextSub, fontSize: 13),
                prefixIcon:
                    const Icon(Icons.search_rounded, color: _kTextSub, size: 20),
                filled: true,
                fillColor: _kSurf2,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              style: const TextStyle(fontSize: 13, color: _kText),
            ),
          ),
          // Selected counter pill
          if (_selected.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: _kRed.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.check_circle_rounded,
                        color: _kRed, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '${_selected.length} exercice(s) à éviter sélectionné(s)',
                      style: const TextStyle(
                        color: _kRed,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 6),
          // Liste groupée par muscle
          Expanded(
            child: _loading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: _kGreen,
                      strokeWidth: 2,
                    ),
                  )
                : (_filtered.isEmpty
                    ? const Center(
                        child: Text(
                          'Aucun exercice trouvé',
                          style: TextStyle(color: _kTextSub),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        children: _grouped.entries.map((entry) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.fromLTRB(2, 14, 2, 6),
                                child: Text(
                                  entry.key.toUpperCase(),
                                  style: const TextStyle(
                                    color: _kGreen,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 0.7,
                                  ),
                                ),
                              ),
                              ...entry.value.map(_buildExerciseRow),
                            ],
                          );
                        }).toList(),
                      )),
          ),
          // Footer actions
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: const BoxDecoration(
              color: _kSurface,
              border: Border(top: BorderSide(color: _kBorder)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _selected.clear()),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _kTextSub,
                      side: const BorderSide(color: _kBorder),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    child: const Text('Tout désélectionner'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  flex: 2,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(context, _selected),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Valider'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _kGreen,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseRow(Map<String, dynamic> e) {
    final id = e['id'] as int?;
    if (id == null) return const SizedBox.shrink();

    final isSelected = _selected.contains(id);
    final name = e['name']?.toString() ?? '';
    final difficulty = e['difficulty']?.toString() ?? '';

    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => setState(() {
        if (isSelected) {
          _selected.remove(id);
        } else {
          _selected.add(id);
        }
      }),
      child: Container(
        margin: const EdgeInsets.only(bottom: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? _kRed.withValues(alpha: 0.06) : _kSurf2,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? _kRed.withValues(alpha: 0.35) : _kBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected
                  ? Icons.check_circle_rounded
                  : Icons.radio_button_unchecked_rounded,
              color: isSelected ? _kRed : _kTextSub,
              size: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: TextStyle(
                      color: isSelected ? _kRed : _kText,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  if (difficulty.isNotEmpty)
                    Text(
                      difficulty,
                      style:
                          const TextStyle(color: _kTextSub, fontSize: 11),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
