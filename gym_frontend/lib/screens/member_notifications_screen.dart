import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/member_notification.dart';
import '../providers/member_notifications_provider.dart';
import '../theme/app_colors.dart';
import '../widgets/app_refresh_button.dart';
import '../widgets/empty_state.dart';
import 'member_plans_catalog_screen.dart';
import 'workout_plan_screen.dart';

class MemberNotificationsScreen extends ConsumerWidget {
  final int memberId;
  final void Function(int tabIndex)? onNavigateTab;

  const MemberNotificationsScreen({
    super.key,
    required this.memberId,
    this.onNavigateTab,
  });

  static const _groupOrder = [
    MemberNotificationGroup.urgent,
    MemberNotificationGroup.training,
    MemberNotificationGroup.messages,
    MemberNotificationGroup.account,
  ];

  static const _groupTitles = {
    MemberNotificationGroup.urgent: 'Important',
    MemberNotificationGroup.training: 'Entraînement',
    MemberNotificationGroup.messages: 'Messages',
    MemberNotificationGroup.account: 'Compte',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(memberNotificationsProvider(memberId));

    return Scaffold(
      backgroundColor: AppColors.bg,
      appBar: AppBar(
        title: const Text('Notifications'),
        backgroundColor: AppColors.surface,
        foregroundColor: AppColors.text,
        elevation: 0,
        actions: [
          AppRefreshButton(
            color: AppColors.textSub,
            onPressed: () => ref.invalidate(memberNotificationsProvider(memberId)),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        ),
        error: (e, _) => Center(child: Text('$e')),
        data: (items) {
          if (items.isEmpty) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: EmptyState(
                icon: Icons.notifications_none_rounded,
                title: 'Aucune notification',
                subtitle: 'Vous êtes à jour. Bon entraînement !',
              ),
            );
          }

          final byGroup = <MemberNotificationGroup, List<MemberNotification>>{};
          for (final n in items) {
            byGroup.putIfAbsent(n.type.group, () => []).add(n);
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final group in _groupOrder)
                if (byGroup[group]?.isNotEmpty == true) ...[
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8, top: 4),
                    child: Text(
                      _groupTitles[group]!,
                      style: const TextStyle(
                        color: AppColors.textSub,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),
                  ...byGroup[group]!.map(
                    (n) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _NotificationTile(
                        notification: n,
                        onTap: () => _handleTap(context, n),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _handleTap(BuildContext context, MemberNotification n) async {
    if (n.type == MemberNotificationType.newPlanOffer) {
      Navigator.pop(context);
      await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => MemberPlansCatalogScreen(memberId: memberId),
        ),
      );
      return;
    }
    if (n.type == MemberNotificationType.coachProposal) {
      Navigator.pop(context);
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const WorkoutPlanScreen()),
      );
      return;
    }
    if (n.tabIndex != null && onNavigateTab != null) {
      onNavigateTab!(n.tabIndex!);
    }
    if (context.mounted) Navigator.pop(context);
  }
}

class _NotificationTile extends StatelessWidget {
  final MemberNotification notification;
  final VoidCallback onTap;

  const _NotificationTile({
    required this.notification,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: notification.color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(notification.icon, color: notification.color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      notification.title,
                      style: const TextStyle(
                        color: AppColors.text,
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      notification.body,
                      style: const TextStyle(
                        color: AppColors.textSub,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textSub),
            ],
          ),
        ),
      ),
    );
  }
}
