import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/prediction_provider.dart';
import '../theme/app_colors.dart';
import '../utils/member_session_launcher.dart';
import '../screens/member_ai_screen.dart';

/// Carte compacte affichant l'aperçu de l'analyse IA :
/// - Statut global (risque faible / modéré / élevé)
/// - Message court basé sur la dernière prédiction
/// - Ouvre l'écran d'analyse détaillée au tap
class MemberAiCompactCard extends ConsumerWidget {
  final int memberId;

  const MemberAiCompactCard({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final predictionAsync = ref.watch(lastPredictionProvider(memberId));

    return predictionAsync.when(
      loading: () => _buildShell(
        context,
        title: 'Analyse IA',
        subtitle: 'Chargement…',
        statusLabel: '…',
        statusColor: AppColors.textSub,
        navigable: false,
      ),
      error: (_, __) => _buildEmpty(context),
      data: (prediction) {
        if (prediction == null) return _buildEmpty(context);
        return _buildWithData(context, prediction);
      },
    );
  }

  // ─────────────────────────────────────────────
  // VARIATIONS
  // ─────────────────────────────────────────────

  Widget _buildEmpty(BuildContext context) {
    return _CardShell(
      onTap: () => MemberSessionLauncher.showStartChooser(
        context,
        memberId: memberId,
      ),
      child: Row(
        children: [
          _buildIconBadge(),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Analyse IA',
                  style: TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Enregistrez une séance pour activer l\'analyse fatigue, blessure et surcharge.',
                  style: TextStyle(color: AppColors.textSub, fontSize: 12),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSub),
        ],
      ),
    );
  }

  Widget _buildWithData(BuildContext context, Map<String, dynamic> prediction) {
    final fatigue = prediction['fatigue'] as Map<String, dynamic>?;
    final injury = prediction['injury'] as Map<String, dynamic>?;
    final overload = prediction['overload'] as Map<String, dynamic>?;

    final fatigueLbl = fatigue?['label']?.toString() ?? '';
    final injuryRiskRaw =
        (injury?['riskLevel'] ?? injury?['risk_level'])?.toString() ?? '';
    final overloadRaw =
        (overload?['riskLevel'] ?? overload?['risk_level'])?.toString() ?? '';

    final highest = _highestRisk(injuryRiskRaw, overloadRaw, fatigueLbl);

    return _CardShell(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MemberAiScreen(memberId: memberId),
        ),
      ),
      child: Row(
        children: [
          _buildIconBadge(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Text(
                      'Analyse IA',
                      style: TextStyle(
                        color: AppColors.text,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildStatusPill(highest),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  highest.message,
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 12,
                    height: 1.35,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textSub),
        ],
      ),
    );
  }

  Widget _buildShell(
    BuildContext context, {
    required String title,
    required String subtitle,
    required String statusLabel,
    required Color statusColor,
    bool navigable = true,
  }) {
    return _CardShell(
      onTap: navigable
          ? () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => MemberAiScreen(memberId: memberId),
                ),
              )
          : null,
      child: Row(
        children: [
          _buildIconBadge(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppColors.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppColors.textSub,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          if (navigable)
            const Icon(Icons.chevron_right_rounded, color: AppColors.textSub),
        ],
      ),
    );
  }

  Widget _buildIconBadge() {
    return Container(
      width: 42,
      height: 42,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppColors.purple, AppColors.blue],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(
        Icons.auto_awesome_rounded,
        color: Colors.white,
        size: 20,
      ),
    );
  }

  Widget _buildStatusPill(_RiskInfo info) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: info.color.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: info.color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: info.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 5),
          Text(
            info.shortLabel,
            style: TextStyle(
              color: info.color,
              fontSize: 10.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // ─────────────────────────────────────────────
  // LOGIQUE DE DÉTERMINATION DU RISQUE
  // ─────────────────────────────────────────────

  _RiskInfo _highestRisk(
    String injuryRaw,
    String overloadRaw,
    String fatigueLbl,
  ) {
    final i = _normalizeRisk(injuryRaw);
    final o = _normalizeRisk(overloadRaw);

    if (i == _RiskLevel.high || o == _RiskLevel.high) {
      return _RiskInfo(
        level: _RiskLevel.high,
        color: AppColors.red,
        shortLabel: 'RISQUE ÉLEVÉ',
        message:
            'Votre dernière séance présente un risque élevé. Privilégiez la récupération.',
      );
    }
    if (i == _RiskLevel.medium || o == _RiskLevel.medium) {
      return _RiskInfo(
        level: _RiskLevel.medium,
        color: AppColors.orange,
        shortLabel: 'RISQUE MODÉRÉ',
        message:
            'Tendance modérée détectée — réduisez l\'intensité ou augmentez le repos.',
      );
    }
    if (fatigueLbl.toLowerCase().contains('fatigué')) {
      return _RiskInfo(
        level: _RiskLevel.medium,
        color: AppColors.orange,
        shortLabel: 'FATIGUE',
        message: 'L\'IA détecte une fatigue post-séance — récupérez bien.',
      );
    }
    return _RiskInfo(
      level: _RiskLevel.low,
      color: AppColors.primary,
      shortLabel: 'BON ÉTAT',
      message: 'Tout va bien — aucun risque significatif détecté.',
    );
  }

  _RiskLevel _normalizeRisk(String raw) {
    final v = raw.toUpperCase();
    if (v.contains('ÉLEV') || v == 'HIGH') return _RiskLevel.high;
    if (v.contains('MODÉR') || v.contains('MODER') || v == 'MEDIUM') {
      return _RiskLevel.medium;
    }
    return _RiskLevel.low;
  }
}

// ─────────────────────────────────────────────
// MODELS
// ─────────────────────────────────────────────

enum _RiskLevel { low, medium, high }

class _RiskInfo {
  final _RiskLevel level;
  final Color color;
  final String shortLabel;
  final String message;

  _RiskInfo({
    required this.level,
    required this.color,
    required this.shortLabel,
    required this.message,
  });
}

// ─────────────────────────────────────────────
// COQUILLE COMMUNE
// ─────────────────────────────────────────────

class _CardShell extends StatelessWidget {
  final VoidCallback? onTap;
  final Widget child;

  const _CardShell({this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppColors.radiusMd),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppColors.radiusMd),
            border: Border.all(color: AppColors.border),
          ),
          child: child,
        ),
      ),
    );
  }
}
