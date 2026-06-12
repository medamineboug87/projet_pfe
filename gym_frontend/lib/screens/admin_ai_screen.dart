import 'package:flutter/material.dart';
import '../services/admin_ai_service.dart';

const Color _kBg = Color(0xFFF4F6FA);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kGreen = Color(0xFF00C853);
const Color _kGreenL = Color(0xFFE8F5E9);
const Color _kBlue = Color(0xFF1976D2);
const Color _kBlueL = Color(0xFFE3F2FD);
const Color _kOrange = Color(0xFFF57C00);
const Color _kOrangeL = Color(0xFFFFF3E0);
const Color _kPurple = Color(0xFF7B1FA2);
const Color _kPurpleL = Color(0xFFF3E5F5);
const Color _kRed = Color(0xFFE53935);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

class AdminAIScreen extends StatefulWidget {
  const AdminAIScreen({super.key});

  @override
  State<AdminAIScreen> createState() => _AdminAIScreenState();
}

class _AdminAIScreenState extends State<AdminAIScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  bool _loading = true;
  bool _retraining = false;
  Map<String, dynamic>? _accuracy;
  Map<String, dynamic>? _status;
  Map<String, dynamic>? _retrainData;
  List<dynamic> _history = [];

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
    final results = await Future.wait([
      AdminAIService.getGlobalAccuracy(),
      AdminAIService.getRetrainStatus(),
      AdminAIService.getRetrainingData(),
      AdminAIService.getRetrainHistory(),
    ]);
    if (mounted) {
      setState(() {
        _accuracy = results[0] as Map<String, dynamic>?;
        _status = results[1] as Map<String, dynamic>?;
        _retrainData = results[2] as Map<String, dynamic>?;
        _history = results[3] as List<dynamic>;
        _loading = false;
      });
    }
  }

  Future<void> _triggerRetrain() async {
    final ready = _status?['readyToRetrain'] == true;
    if (!ready) {
      _snack('Minimum ${_status?['minimumRequired'] ?? 10} feedbacks requis', _kOrange);
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Lancer le réentraînement ?'),
        content: const Text(
          'Les modèles fatigue et blessure seront mis à jour avec les corrections des coaches.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Annuler')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(backgroundColor: _kPurple),
            child: const Text('Lancer'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _retraining = true);
    final result = await AdminAIService.triggerRetrain();
    if (mounted) {
      setState(() => _retraining = false);
      _snack(
        result['message']?.toString() ?? 'Terminé',
        result['success'] == true ? _kGreen : _kRed,
      );
      await _load();
    }
  }

  void _snack(String msg, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: color,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        backgroundColor: _kSurface,
        title: const Text('Intelligence artificielle', style: TextStyle(fontWeight: FontWeight.w800)),
        bottom: TabBar(
          controller: _tabs,
          labelColor: _kPurple,
          unselectedLabelColor: _kTextSub,
          indicatorColor: _kPurple,
          tabs: const [
            Tab(text: 'Performances'),
            Tab(text: 'Réentraînement'),
          ],
        ),
        actions: [
          IconButton(icon: const Icon(Icons.refresh_rounded), onPressed: _load),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _kPurple))
          : TabBarView(
              controller: _tabs,
              children: [_buildStatsTab(), _buildRetrainTab()],
            ),
    );
  }

  Widget _buildStatsTab() {
    final fatigue = _accuracy?['fatigue'] as Map<String, dynamic>?;
    final injury = _accuracy?['injury'] as Map<String, dynamic>?;
    final totalCorrections =
        _accuracy?['totalCorrections'] ?? _accuracy?['correctionsCount'] ?? 0;
    final totalFeedbacks = _accuracy?['totalFeedbacks'] ?? 0;
    final pendingFeedbacks = _status?['pendingFeedbacks'] ??
        _accuracy?['pendingRetrainingFeedbacks'] ??
        _retrainData?['totalFeedbacks'] ??
        _retrainData?['totalSamples'] ??
        0;
    Map<String, dynamic>? lastSuccess;
    for (final item in _history) {
      if (item is Map && item['success'] == true) {
        lastSuccess = Map<String, dynamic>.from(item);
        break;
      }
    }

    return RefreshIndicator(
      onRefresh: _load,
      color: _kPurple,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: _kPurpleL,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _kPurple.withValues(alpha: 0.2)),
            ),
            child: const Text(
              'Ces indicateurs mesurent la précision selon les évaluations des coaches '
              '(correct / incorrect), pas le nombre de prédictions IA.',
              style: TextStyle(color: _kTextSub, fontSize: 11, height: 1.4),
            ),
          ),
          _metricCard(
            'Corrections enregistrées',
            '$totalCorrections',
            Icons.rate_review_rounded,
            _kBlue,
            _kBlueL,
            subtitle: '$totalFeedbacks feedback(s) au total',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _metricCard(
                  'Fatigue',
                  _formatAccuracy(fatigue),
                  Icons.battery_alert_rounded,
                  _kOrange,
                  _kOrangeL,
                  subtitle: _evaluatedLabel(fatigue),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _metricCard(
                  'Blessure',
                  _formatAccuracy(injury),
                  Icons.healing_rounded,
                  _kRed,
                  const Color(0xFFFFEBEE),
                  subtitle: _evaluatedLabel(injury),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text('Données d\'apprentissage', style: TextStyle(fontWeight: FontWeight.w800, color: _kText)),
          const SizedBox(height: 8),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _kBorder),
            ),
            child: Text(
              'Feedbacks disponibles pour retrain : $pendingFeedbacks\n'
              'Seuil minimum : ${_status?['minimumRequired'] ?? 10}\n'
              'Qualité globale : ${_accuracy?['qualityLabel'] ?? '—'}',
              style: const TextStyle(color: _kTextSub, fontSize: 13, height: 1.5),
            ),
          ),
          if (lastSuccess != null) ...[
            const SizedBox(height: 16),
            const Text('Dernier réentraînement réussi', style: TextStyle(fontWeight: FontWeight.w800, color: _kText)),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: _kGreenL,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _kGreen.withValues(alpha: 0.25)),
              ),
              child: Text(
                'Date : ${lastSuccess['timestamp'] ?? lastSuccess['date'] ?? '—'}\n'
                'Feedbacks utilisés : ${lastSuccess['feedbacksUsed'] ?? '—'}\n'
                'Version modèle : ${lastSuccess['modelVersion'] ?? '—'}',
                style: const TextStyle(color: _kTextSub, fontSize: 13, height: 1.5),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _formatAccuracy(Map<String, dynamic>? model) {
    if (model == null) return '—';
    final raw = model['accuracy'] ?? model['accuracyValue'];
    if (raw == null) return '—';
    if (raw is num) {
      final evaluated = (model['evaluated'] as num?)?.toInt() ?? 0;
      if (evaluated <= 0) return 'Données insuffisantes';
      return '${raw.toStringAsFixed(1)}%';
    }
    return raw.toString();
  }

  String? _evaluatedLabel(Map<String, dynamic>? model) {
    final evaluated = (model?['evaluated'] as num?)?.toInt();
    if (evaluated == null) return null;
    return '$evaluated évaluation(s) coach';
  }

  Widget _buildRetrainTab() {
    final progress = (_status?['progress'] as num?)?.toInt() ?? 0;
    final pending = _status?['pendingFeedbacks'] ?? 0;
    final minReq = _status?['minimumRequired'] ?? 10;
    final ready = _status?['readyToRetrain'] == true;

    return RefreshIndicator(
      onRefresh: _load,
      color: _kPurple,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: _kSurface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: _kBorder),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Progression feedbacks', style: TextStyle(fontWeight: FontWeight.w800, color: _kText)),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress / 100,
                    minHeight: 10,
                    backgroundColor: _kPurpleL,
                    color: ready ? _kGreen : _kPurple,
                  ),
                ),
                const SizedBox(height: 8),
                Text('$pending / $minReq feedbacks', style: const TextStyle(color: _kTextSub, fontSize: 12)),
                if (_status?['lastRetrainAt'] != null) ...[
                  const SizedBox(height: 8),
                  Text('Dernier retrain : ${_status!['lastRetrainAt']}', style: const TextStyle(color: _kTextSub, fontSize: 11)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              onPressed: _retraining || !ready ? null : _triggerRetrain,
              icon: _retraining
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.model_training_rounded),
              label: Text(_retraining ? 'Réentraînement…' : 'Déclencher le réentraînement'),
              style: FilledButton.styleFrom(
                backgroundColor: _kPurple,
                disabledBackgroundColor: _kPurple.withValues(alpha: 0.4),
              ),
            ),
          ),
          const SizedBox(height: 24),
          const Text('Historique', style: TextStyle(fontWeight: FontWeight.w800, color: _kText)),
          const SizedBox(height: 8),
          if (_history.isEmpty)
            const Text('Aucun réentraînement enregistré', style: TextStyle(color: _kTextSub))
          else
            ..._history.take(15).map((h) {
              final m = h as Map<String, dynamic>;
              final ok = m['success'] == true;
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _kSurface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _kBorder),
                ),
                child: Row(
                  children: [
                    Icon(
                      ok ? Icons.check_circle_rounded : Icons.warning_rounded,
                      color: ok ? _kGreen : _kOrange,
                      size: 20,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            m['timestamp']?.toString() ?? m['date']?.toString() ?? '—',
                            style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12, color: _kText),
                          ),
                          Text(
                            m['message']?.toString() ?? (ok ? 'Succès' : 'Échec / simulation'),
                            style: const TextStyle(color: _kTextSub, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _metricCard(
    String label,
    String value,
    IconData icon,
    Color color,
    Color bg, {
    String? subtitle,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
                Text(
                  value,
                  style: TextStyle(
                    color: color,
                    fontSize: value.length > 14 ? 14 : 22,
                    fontWeight: FontWeight.w900,
                  ),
                ),
                if (subtitle != null)
                  Text(subtitle, style: TextStyle(color: color.withValues(alpha: 0.8), fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
