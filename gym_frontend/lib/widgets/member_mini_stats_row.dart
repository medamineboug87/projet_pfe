import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../providers/session_provider.dart';
import '../theme/app_colors.dart';

/// Ligne horizontale de 4 mini-statistiques :
/// 🔥 Cette semaine, 💪 Total séances, 🏋️ Volume kg, ⏱ Dernière séance
class MemberMiniStatsRow extends ConsumerWidget {
  final int memberId;
  const MemberMiniStatsRow({super.key, required this.memberId});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(sessionsProvider(memberId));

    return async.when(
      loading: () => const _SkeletonRow(),
      error: (_, __) => const _SkeletonRow(),
      data: (sessions) {
        final stats = _computeStats(sessions);
        return Row(
          children: [
            Expanded(
              child: _MiniStatCard(
                icon: Icons.local_fire_department_rounded,
                iconColor: AppColors.orange,
                value: '${stats.thisWeek}',
                label: 'Cette semaine',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStatCard(
                icon: Icons.fitness_center_rounded,
                iconColor: AppColors.primary,
                value: '${stats.total}',
                label: 'Séances',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStatCard(
                icon: Icons.scale_rounded,
                iconColor: AppColors.blue,
                value: _formatVolume(stats.totalVolumeKg),
                label: 'Volume',
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _MiniStatCard(
                icon: Icons.schedule_rounded,
                iconColor: AppColors.purple,
                value: stats.lastSessionAgoLabel,
                label: 'Dernière',
              ),
            ),
          ],
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  // CALCUL DES STATS
  // ─────────────────────────────────────────────

  _Stats _computeStats(List<dynamic> sessions) {
    final now = DateTime.now();
    final cutoffWeek = now.subtract(const Duration(days: 7));

    var thisWeek = 0;
    var totalVolume = 0.0;
    DateTime? lastDate;

    for (final raw in sessions) {
      if (raw is! Map) continue;
      final s = raw.cast<String, dynamic>();
      final dateStr = s['date']?.toString();
      if (dateStr != null) {
        try {
          final d = DateTime.parse(dateStr);
          if (!d.isBefore(cutoffWeek)) thisWeek++;
          if (lastDate == null || d.isAfter(lastDate)) lastDate = d;
        } catch (_) {}
      }
      final w = (s['weightLifted'] as num?)?.toDouble() ?? 0.0;
      totalVolume += w;
    }

    return _Stats(
      thisWeek: thisWeek,
      total: sessions.length,
      totalVolumeKg: totalVolume,
      lastSessionAgoLabel: _agoLabel(lastDate),
    );
  }

  String _agoLabel(DateTime? last) {
    if (last == null) return '—';
    final diff = DateTime.now().difference(last);
    if (diff.inDays >= 1) return '${diff.inDays}j';
    if (diff.inHours >= 1) return '${diff.inHours}h';
    return 'Auj.';
  }

  String _formatVolume(double kg) {
    if (kg >= 1000) {
      final t = (kg / 1000);
      return '${t.toStringAsFixed(t >= 10 ? 0 : 1)}t';
    }
    return '${kg.toStringAsFixed(0)}kg';
  }
}

// ─────────────────────────────────────────────
// MODELS
// ─────────────────────────────────────────────

class _Stats {
  final int thisWeek;
  final int total;
  final double totalVolumeKg;
  final String lastSessionAgoLabel;

  _Stats({
    required this.thisWeek,
    required this.total,
    required this.totalVolumeKg,
    required this.lastSessionAgoLabel,
  });
}

// ─────────────────────────────────────────────
// SOUS-WIDGETS
// ─────────────────────────────────────────────

class _MiniStatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String value;
  final String label;

  const _MiniStatCard({
    required this.icon,
    required this.iconColor,
    required this.value,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.radiusMd),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Icon(icon, color: iconColor, size: 20),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: iconColor,
                fontSize: 19,
                fontWeight: FontWeight.w900,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSub,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

class _SkeletonRow extends StatelessWidget {
  const _SkeletonRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(4, (i) {
        return Expanded(
          child: Container(
            margin: EdgeInsets.only(right: i == 3 ? 0 : 10),
            height: 78,
            decoration: BoxDecoration(
              color: AppColors.surface2,
              borderRadius: BorderRadius.circular(AppColors.radiusMd),
            ),
          ),
        );
      }),
    );
  }
}
