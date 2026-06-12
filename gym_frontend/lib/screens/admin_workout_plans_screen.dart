import 'package:flutter/material.dart';
import '../services/admin_workout_plan_service.dart';

const Color _kBg = Color(0xFFF4F6FA);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kGreen = Color(0xFF00C853);
const Color _kGreenL = Color(0xFFE8F5E9);
const Color _kBlue = Color(0xFF1976D2);
const Color _kOrange = Color(0xFFF57C00);
const Color _kRed = Color(0xFFE53935);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

const List<String> _weekDays = [
  'Lundi',
  'Mardi',
  'Mercredi',
  'Jeudi',
  'Vendredi',
  'Samedi',
  'Dimanche',
];

const List<String> _sessionTypes = [
  'REPOS',
  'PUSH',
  'PULL',
  'LEGS',
  'UPPER',
  'LOWER',
  'FULL BODY',
  'CARDIO',
];

class AdminWorkoutPlansScreen extends StatefulWidget {
  const AdminWorkoutPlansScreen({super.key});

  @override
  State<AdminWorkoutPlansScreen> createState() => _AdminWorkoutPlansScreenState();
}

class _AdminWorkoutPlansScreenState extends State<AdminWorkoutPlansScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _loading = true;
  List<dynamic> _templates = [];
  List<dynamic> _assignments = [];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 2, vsync: this);
    _load();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final data = await Future.wait([
      AdminWorkoutPlanService.listTemplates(),
      AdminWorkoutPlanService.listAssignments(),
    ]);
    if (mounted) {
      setState(() {
        _templates = data[0] as List<dynamic>;
        _assignments = data[1] as List<dynamic>;
        _loading = false;
      });
    }
  }

  void _snack(String msg, {bool ok = true}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: ok ? _kGreen : _kRed,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _showTemplateDialog({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final keyCtrl = TextEditingController(text: existing?['planKey']?.toString() ?? '');
    final nameCtrl = TextEditingController(
      text: existing?['displayName']?.toString() ?? existing?['name']?.toString() ?? '',
    );
    final levelCtrl = TextEditingController(text: existing?['level']?.toString() ?? 'Intermédiaire');
    final daysCtrl = TextEditingController(text: '${existing?['days'] ?? 4}');
    final descCtrl = TextEditingController(text: existing?['description']?.toString() ?? '');

    final schedule = _scheduleFromExisting(existing);
    final typeByDay = <String, String>{};
    final musclesByDay = <String, TextEditingController>{};
    for (final day in _weekDays) {
      final dayData = schedule[day];
      final map = dayData is Map ? Map<String, dynamic>.from(dayData) : <String, dynamic>{};
      typeByDay[day] = map['type']?.toString() ?? 'REPOS';
      musclesByDay[day] = TextEditingController(text: map['muscles']?.toString() ?? '');
    }

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setD) => AlertDialog(
          title: Text(isEdit ? 'Modifier le plan' : 'Nouveau plan'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!isEdit)
                    TextField(
                      controller: keyCtrl,
                      decoration: const InputDecoration(labelText: 'Clé (ex: MY_PLAN)'),
                      textCapitalization: TextCapitalization.characters,
                    ),
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Nom affiché')),
                  TextField(controller: levelCtrl, decoration: const InputDecoration(labelText: 'Niveau')),
                  TextField(
                    controller: daysCtrl,
                    decoration: const InputDecoration(labelText: 'Jours actifs / semaine'),
                    keyboardType: TextInputType.number,
                  ),
                  TextField(
                    controller: descCtrl,
                    decoration: const InputDecoration(labelText: 'Description'),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Planning hebdomadaire',
                    style: TextStyle(fontWeight: FontWeight.w800, color: _kText, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Choisissez le type de séance et les groupes musculaires pour chaque jour.',
                    style: TextStyle(color: _kTextSub, fontSize: 11),
                  ),
                  const SizedBox(height: 10),
                  ..._weekDays.map((day) {
                    final type = typeByDay[day] ?? 'REPOS';
                    final isRest = type == 'REPOS';
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: _kBg,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: _kBorder),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(day, style: const TextStyle(fontWeight: FontWeight.w700, color: _kText)),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: DropdownButtonFormField<String>(
                                  value: type,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Type',
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                                  ),
                                  items: _sessionTypes
                                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                                      .toList(),
                                  onChanged: (v) {
                                    if (v == null) return;
                                    setD(() {
                                      typeByDay[day] = v;
                                      if (v == 'REPOS') {
                                        musclesByDay[day]!.text = '';
                                      }
                                    });
                                  },
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                flex: 3,
                                child: TextField(
                                  controller: musclesByDay[day],
                                  enabled: !isRest,
                                  decoration: InputDecoration(
                                    labelText: isRest ? 'Repos' : 'Muscles ciblés',
                                    hintText: isRest ? '—' : 'Ex: Pectoraux + Dorsaux',
                                    isDense: true,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Annuler')),
            FilledButton(
              onPressed: () async {
                final scheduleMap = <String, dynamic>{};
                for (final day in _weekDays) {
                  final type = typeByDay[day] ?? 'REPOS';
                  final muscles = musclesByDay[day]!.text.trim();
                  scheduleMap[day] = {
                    'type': type,
                    'muscles': type == 'REPOS' ? '' : muscles,
                  };
                }

                final activeDays = scheduleMap.values
                    .where((d) => (d as Map)['type'] != 'REPOS')
                    .length;
                final parsedDays = int.tryParse(daysCtrl.text) ?? activeDays;

                final body = <String, dynamic>{
                  if (!isEdit) 'planKey': keyCtrl.text.trim().toUpperCase(),
                  'displayName': nameCtrl.text.trim(),
                  'level': levelCtrl.text.trim(),
                  'days': parsedDays > 0 ? parsedDays : activeDays,
                  'description': descCtrl.text.trim(),
                  'benefits': 'Plan personnalisé par l\'administration.',
                  'schedule': scheduleMap,
                };

                if (body['displayName']?.toString().isEmpty ?? true) {
                  _snack('Nom affiché requis', ok: false);
                  return;
                }
                if (!isEdit && (body['planKey']?.toString().isEmpty ?? true)) {
                  _snack('Clé du plan requise', ok: false);
                  return;
                }

                final result = isEdit
                    ? await AdminWorkoutPlanService.updateTemplate(
                        (existing['id'] as num).toInt(),
                        body,
                      )
                    : await AdminWorkoutPlanService.createTemplate(body);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                _snack(
                  result['success'] == true ? 'Plan enregistré' : (result['message'] ?? 'Erreur'),
                  ok: result['success'] == true,
                );
                if (result['success'] == true) _load();
              },
              child: const Text('Enregistrer'),
            ),
          ],
        ),
      ),
    );

    for (final c in musclesByDay.values) {
      c.dispose();
    }
  }

  Map<String, dynamic> _scheduleFromExisting(Map<String, dynamic>? existing) {
    if (existing != null && existing['schedule'] is Map) {
      return Map<String, dynamic>.from(existing['schedule'] as Map);
    }
    return _defaultSchedule();
  }

  Map<String, dynamic> _defaultSchedule() {
    return {
      'Lundi': {'type': 'UPPER', 'muscles': 'Pectoraux + Dorsaux'},
      'Mardi': {'type': 'REPOS', 'muscles': ''},
      'Mercredi': {'type': 'LOWER', 'muscles': 'Quadriceps + Fessiers'},
      'Jeudi': {'type': 'REPOS', 'muscles': ''},
      'Vendredi': {'type': 'FULL BODY', 'muscles': 'Tout le corps'},
      'Samedi': {'type': 'REPOS', 'muscles': ''},
      'Dimanche': {'type': 'REPOS', 'muscles': ''},
    };
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        title: const Text('Plans d\'entraînement', style: TextStyle(fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: _kGreen,
          tabs: const [
            Tab(text: 'Catalogue'),
            Tab(text: 'Assignations'),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      floatingActionButton: _tabs.index == 0
          ? FloatingActionButton.extended(
              onPressed: _showTemplateDialog,
              backgroundColor: _kGreen,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nouveau plan'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _kGreen))
          : TabBarView(
              controller: _tabs,
              children: [_buildTemplatesTab(), _buildAssignmentsTab()],
            ),
    );
  }

  Widget _buildTemplatesTab() {
    if (_templates.isEmpty) {
      return const Center(child: Text('Aucun plan — créez-en un', style: TextStyle(color: _kTextSub)));
    }
    return RefreshIndicator(
      onRefresh: _load,
      color: _kGreen,
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 80),
        itemCount: _templates.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (_, i) {
          final t = _templates[i] as Map<String, dynamic>;
          final active = t['active'] != false;
          final id = (t['id'] as num?)?.toInt();
          return Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t['displayName']?.toString() ?? t['name']?.toString() ?? '—',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: active ? _kText : _kTextSub,
                        ),
                      ),
                      Text(
                        '${t['planKey']} • ${t['level'] ?? ''} • ${t['days'] ?? ''} j/sem',
                        style: const TextStyle(color: _kTextSub, fontSize: 11),
                      ),
                      if (!active)
                        const Text('Inactif', style: TextStyle(color: _kOrange, fontSize: 10)),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit_rounded, color: _kBlue, size: 20),
                  onPressed: () => _showTemplateDialog(existing: t),
                ),
                if (id != null)
                  IconButton(
                    icon: Icon(
                      active ? Icons.toggle_on_rounded : Icons.toggle_off_rounded,
                      color: active ? _kGreen : _kOrange,
                    ),
                    onPressed: () async {
                      final ok = await AdminWorkoutPlanService.setActive(id, !active);
                      _snack(ok ? (active ? 'Plan désactivé' : 'Plan activé') : 'Erreur', ok: ok);
                      if (ok) _load();
                    },
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildAssignmentsTab() {
    return RefreshIndicator(
      onRefresh: _load,
      color: _kGreen,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 12),
            child: Text(
              'Plans actifs acceptés par les membres et propositions en attente envoyées par les coaches.',
              style: TextStyle(color: _kTextSub, fontSize: 12),
            ),
          ),
          if (_assignments.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: Text('Aucune assignation', style: TextStyle(color: _kTextSub))),
            )
          else
            ..._assignments.map((a) {
              final m = a as Map<String, dynamic>;
              final isProposal = m['recordType'] == 'PROPOSAL';
              final planType = m['planType']?.toString() ?? 'STANDARD';
              final typeLabel = planType == 'CUSTOM' ? 'Personnalisé (coach)' : 'Standard (admin)';
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: _kSurface,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: isProposal ? _kOrange.withValues(alpha: 0.5) : _kBorder,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            m['memberName']?.toString() ?? 'Membre #${m['memberId']}',
                            style: const TextStyle(fontWeight: FontWeight.w800, color: _kText),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: isProposal ? _kOrange.withValues(alpha: 0.15) : _kGreenL,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            isProposal ? 'En attente' : 'Actif',
                            style: TextStyle(
                              color: isProposal ? _kOrange : _kGreen,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Plan : ${m['displayName'] ?? m['planKey']}',
                      style: const TextStyle(color: _kGreen, fontSize: 12),
                    ),
                    Text('Type : $typeLabel', style: const TextStyle(color: _kTextSub, fontSize: 11)),
                    if (m['coachName'] != null)
                      Text(
                        'Coach responsable : ${m['coachName']}',
                        style: const TextStyle(color: _kTextSub, fontSize: 11),
                      ),
                    if (m['coachNotes'] != null && m['coachNotes'].toString().isNotEmpty)
                      Text('Notes : ${m['coachNotes']}', style: const TextStyle(color: _kTextSub, fontSize: 11)),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }
}
