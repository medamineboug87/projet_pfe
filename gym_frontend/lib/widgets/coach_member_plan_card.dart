import 'package:flutter/material.dart';
import '../screens/coach_custom_plan_editor_screen.dart';
import '../services/workout_plan_service.dart';
import '../theme/app_colors.dart';

/// Assignation de plan d'entraînement (standard ou personnalisé) — vue coach.
/// Plan personnalisé → ouvre `CoachCustomPlanEditorScreen` (form complet
/// jour par jour avec type, muscles, durée).
class CoachMemberPlanCard extends StatefulWidget {
  final int memberId;
  final String memberName;

  const CoachMemberPlanCard({
    super.key,
    required this.memberId,
    required this.memberName,
  });

  @override
  State<CoachMemberPlanCard> createState() => _CoachMemberPlanCardState();
}

class _CoachMemberPlanCardState extends State<CoachMemberPlanCard> {
  List<Map<String, dynamic>> _templates = [];
  Map<String, dynamic>? _assignment;
  String? _selectedPlanKey;
  final _notesCtrl = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  bool _showCustom = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final templates = await WorkoutPlanService.fetchTemplates();
    final assignment = await WorkoutPlanService.fetchAssignment(widget.memberId);
    if (mounted) {
      setState(() {
        _templates = templates;
        _assignment = assignment;
        _selectedPlanKey = assignment?['planKey']?.toString();
        _notesCtrl.text = assignment?['coachNotes']?.toString() ?? '';
        _loading = false;
      });
    }
  }

  Future<void> _assignStandard() async {
    if (_selectedPlanKey == null) return;
    setState(() => _saving = true);
    final ok = await WorkoutPlanService.assignPlan(
      memberId: widget.memberId,
      planKeyOrName: _selectedPlanKey!,
      coachNotes: _notesCtrl.text.trim(),
    );
    if (mounted) {
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Plan assigné au membre'
                : 'Erreur (membre assigné à vous ?)',
          ),
          backgroundColor: ok ? null : AppColors.red,
        ),
      );
      if (ok) _load();
    }
  }

  Future<void> _openCustomPlanEditor() async {
    final result = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => CoachCustomPlanEditorScreen(
          memberId: widget.memberId,
          memberName: widget.memberName,
        ),
      ),
    );
    if (result == true && mounted) _load();
  }

  Future<void> _confirmAndRemovePlan() async {
    final currentName = _assignment?['displayName']?.toString() ?? 'ce plan';

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
        ),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: AppColors.red),
            SizedBox(width: 8),
            Text('Retirer le plan ?'),
          ],
        ),
        content: Text(
          'Voulez-vous retirer "$currentName" du membre ${widget.memberName} ? '
          'Le membre n\'aura plus de plan actif tant qu\'aucun nouveau plan '
          'ne lui sera assigné.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Annuler',
              style: TextStyle(color: AppColors.textSub),
            ),
          ),
          ElevatedButton.icon(
            onPressed: () => Navigator.pop(ctx, true),
            icon: const Icon(Icons.delete_outline_rounded, size: 18),
            label: const Text('Retirer'),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );

    if (confirm != true || !mounted) return;

    setState(() => _saving = true);
    final ok = await WorkoutPlanService.removeAssignment(widget.memberId);
    if (!mounted) return;
    setState(() => _saving = false);

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Plan retiré du membre'
              : 'Impossible de retirer ce plan (peut-être assigné par un autre coach ?)',
        ),
        backgroundColor: ok ? AppColors.primary : AppColors.red,
      ),
    );

    if (ok) _load();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.only(bottom: 16),
        child: Center(
          child: SizedBox(
            height: 28,
            width: 28,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: AppColors.primary,
            ),
          ),
        ),
      );
    }

    final currentName = _assignment?['displayName']?.toString();
    final planType = _assignment?['planType']?.toString();

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.calendar_month_rounded,
                color: AppColors.primary,
                size: 20,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Plan d\'entraînement',
                  style: TextStyle(
                    color: AppColors.text,
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                  ),
                ),
              ),
            ],
          ),
          if (currentName != null) ...[
            const SizedBox(height: 8),
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.primaryLight,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.primary.withValues(alpha: 0.25),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: AppColors.primary,
                    size: 18,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Plan actif : $currentName',
                          style: const TextStyle(
                            color: AppColors.primaryDark,
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          planType == 'CUSTOM'
                              ? 'Plan personnalisé'
                              : 'Plan standard',
                          style: const TextStyle(
                            color: AppColors.textSub,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: _saving ? null : _confirmAndRemovePlan,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 16,
                      color: AppColors.red,
                    ),
                    label: const Text(
                      'Retirer',
                      style: TextStyle(
                        color: AppColors.red,
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 0,
                      ),
                      minimumSize: const Size(0, 32),
                    ),
                  ),
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 8),
            const Text(
              'Aucun plan actif — assignez un plan standard ou personnalisé.',
              style: TextStyle(color: AppColors.textSub, fontSize: 12),
            ),
          ],
          const SizedBox(height: 12),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Plan standard')),
              ButtonSegment(value: true, label: Text('Personnalisé')),
            ],
            selected: {_showCustom},
            onSelectionChanged: (s) => setState(() => _showCustom = s.first),
          ),
          const SizedBox(height: 14),
          if (!_showCustom) ..._buildStandardSection() else ..._buildCustomSection(),
        ],
      ),
    );
  }

  // ─── Bloc plan standard ──────────────────────
  List<Widget> _buildStandardSection() {
    return [
      DropdownButtonFormField<String>(
        value: _selectedPlanKey,
        decoration: InputDecoration(
          labelText: 'Plan catalogue pour ${widget.memberName}',
          filled: true,
          fillColor: AppColors.surface2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
        ),
        items: _templates
            .map(
              (p) => DropdownMenuItem(
                value: p['planKey']?.toString() ?? p['name']?.toString(),
                child: Text(
                  p['displayName']?.toString() ?? p['name']?.toString() ?? '',
                ),
              ),
            )
            .toList(),
        onChanged: (v) => setState(() => _selectedPlanKey = v),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _notesCtrl,
        maxLines: 2,
        decoration: InputDecoration(
          labelText: 'Message au membre (optionnel)',
          filled: true,
          fillColor: AppColors.surface2,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _saving || _selectedPlanKey == null
              ? null
              : _assignStandard,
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
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ),
    ];
  }

  // ─── Bloc plan personnalisé ──────────────────
  // Devient un teaser qui invite à ouvrir l'éditeur dédié.
  List<Widget> _buildCustomSection() {
    return [
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppColors.primaryLight,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: AppColors.primary.withValues(alpha: 0.25),
          ),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  color: AppColors.primaryDark,
                  size: 18,
                ),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Construire un plan sur mesure',
                    style: TextStyle(
                      color: AppColors.primaryDark,
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 6),
            Text(
              'Configurez chaque jour de la semaine : type de séance, '
              'muscles ciblés et durée recommandée. Idéal pour adapter au '
              'profil médical et aux objectifs du membre.',
              style: TextStyle(
                color: AppColors.text,
                fontSize: 12,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      SizedBox(
        width: double.infinity,
        child: ElevatedButton.icon(
          onPressed: _openCustomPlanEditor,
          icon: const Icon(Icons.tune_rounded),
          label: const Text('Ouvrir l\'éditeur de plan'),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.primary,
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 12),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            elevation: 0,
          ),
        ),
      ),
    ];
  }
}
