import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../services/plan_service.dart';

const Color _kBg = Color(0xFFF4F6FA);
const Color _kSurface = Color(0xFFFFFFFF);
const Color _kGreen = Color(0xFF00897B);
const Color _kText = Color(0xFF1A2340);
const Color _kTextSub = Color(0xFF6B7A99);
const Color _kBorder = Color(0xFFDDE2EE);

/// Catalogue des offres d'abonnement (consultation uniquement).
class MemberPlansCatalogScreen extends StatefulWidget {
  final int memberId;

  const MemberPlansCatalogScreen({super.key, required this.memberId});

  @override
  State<MemberPlansCatalogScreen> createState() =>
      _MemberPlansCatalogScreenState();
}

class _MemberPlansCatalogScreenState extends State<MemberPlansCatalogScreen> {
  bool _loading = true;
  List<SubscriptionPlanModel> _plans = [];
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final plans = await PlanService.getActivePlans();
      await PlanOffersTracker.markAllSeen(widget.memberId, plans);
      if (mounted) {
        setState(() {
          _plans = plans;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  Color _parseColor(String hex) {
    try {
      final h = hex.replaceFirst('#', '');
      return Color(int.parse('FF$h', radix: 16));
    } catch (_) {
      return _kGreen;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        title: const Text(
          'Offres & abonnements',
          style: TextStyle(fontWeight: FontWeight.w800, color: _kText),
        ),
        backgroundColor: _kSurface,
        foregroundColor: _kText,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            onPressed: _load,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: _kGreen))
          : _error != null
              ? Center(child: Text(_error!, style: const TextStyle(color: _kTextSub)))
              : _plans.isEmpty
                  ? const Center(
                      child: Text(
                        'Aucune offre disponible pour le moment.',
                        style: TextStyle(color: _kTextSub),
                      ),
                    )
                  : RefreshIndicator(
                      onRefresh: () async {
                        await _load();
                        final plans = await PlanService.getActivePlans();
                        await PlanOffersTracker.markAllSeen(widget.memberId, plans);
                      },
                      color: _kGreen,
                      child: ListView.separated(
                        padding: const EdgeInsets.all(16),
                        itemCount: _plans.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (context, i) {
                          final p = _plans[i];
                          final color = _parseColor(p.color);
                          return Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: _kSurface,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: _kBorder),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(p.emoji, style: const TextStyle(fontSize: 32)),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              p.displayName,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 16,
                                                color: _kText,
                                              ),
                                            ),
                                          ),
                                          if (p.isCustom)
                                            Container(
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 4,
                                              ),
                                              decoration: BoxDecoration(
                                                color: color.withValues(alpha: 0.15),
                                                borderRadius: BorderRadius.circular(8),
                                              ),
                                              child: Text(
                                                'Offre',
                                                style: TextStyle(
                                                  color: color,
                                                  fontSize: 10,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      if (p.description != null &&
                                          p.description!.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          p.description!,
                                          style: const TextStyle(
                                            color: _kTextSub,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ],
                                      const SizedBox(height: 10),
                                      Text(
                                        '${p.price.toStringAsFixed(0)} DT / ${p.durationLabel}',
                                        style: TextStyle(
                                          color: color,
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      const Text(
                                        'Pour souscrire, contactez l\'administration de la salle.',
                                        style: TextStyle(
                                          color: _kTextSub,
                                          fontSize: 11,
                                          fontStyle: FontStyle.italic,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ),
    );
  }
}

/// Détecte les plans non encore vus par le membre (pour notifications).
class PlanOffersTracker {
  static String _prefsKey(int memberId) => 'seen_plan_ids_$memberId';

  static Future<List<SubscriptionPlanModel>> getUnseenOffers(int memberId) async {
    final plans = await PlanService.getActivePlans();
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getStringList(_prefsKey(memberId)) ?? [];
    if (seen.isEmpty) return [];

    return plans.where((p) => !seen.contains(p.id.toString())).toList();
  }

  static Future<void> markAllSeen(int memberId, List<SubscriptionPlanModel> plans) async {
    final prefs = await SharedPreferences.getInstance();
    final ids = plans.map((p) => p.id.toString()).toList()..sort();
    await prefs.setStringList(_prefsKey(memberId), ids);
  }
}
