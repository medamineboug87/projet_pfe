import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/member_notification.dart';
import '../providers/message_provider.dart';
import '../providers/subscription_provider.dart';
import '../services/member_profile_service.dart';
import '../services/muscle_recovery_service.dart';
import '../services/workout_plan_service.dart';
import '../screens/member_plans_catalog_screen.dart';
import '../theme/app_colors.dart';

final memberNotificationsProvider =
    FutureProvider.family<List<MemberNotification>, int>((ref, memberId) async {
  final notifications = <MemberNotification>[];

  final sub = await ref.watch(activeSubscriptionProvider(memberId).future);
  if (sub?['isExpiring'] == true) {
    final days = sub?['daysRemaining'] ?? 0;
    notifications.add(
      MemberNotification(
        id: 'sub_expiring',
        type: MemberNotificationType.subscription,
        title: 'Abonnement bientôt expiré',
        body: 'Il vous reste $days jour${days > 1 ? 's' : ''}. Pensez à renouveler.',
        icon: Icons.card_membership_rounded,
        color: AppColors.orange,
        tabIndex: 2,
        priority: 10,
      ),
    );
  }
  if (sub?['hasSubscription'] != true) {
    notifications.add(
      const MemberNotification(
        id: 'sub_none',
        type: MemberNotificationType.subscription,
        title: 'Pas d\'abonnement actif',
        body: 'Contactez la réception pour activer votre accès.',
        icon: Icons.lock_outline_rounded,
        color: AppColors.red,
        tabIndex: 3,
        priority: 9,
      ),
    );
  }

  final coachUnread =
      await ref.watch(memberUnreadFromCoachProvider.future).catchError((_) => 0);
  if (coachUnread > 0) {
    notifications.add(
      MemberNotification(
        id: 'msg_coach',
        type: MemberNotificationType.messageCoach,
        title: 'Message${coachUnread > 1 ? 's' : ''} du coach',
        body: '$coachUnread non lu${coachUnread > 1 ? 's' : ''}',
        icon: Icons.sports_rounded,
        color: AppColors.primary,
        tabIndex: 3,
        priority: 8,
      ),
    );
  }

  final adminUnread =
      await ref.watch(memberUnreadFromAdminProvider.future).catchError((_) => 0);
  if (adminUnread > 0) {
    notifications.add(
      MemberNotification(
        id: 'msg_admin',
        type: MemberNotificationType.messageAdmin,
        title: 'Support salle',
        body: '$adminUnread message${adminUnread > 1 ? 's' : ''} non lu${adminUnread > 1 ? 's' : ''}',
        icon: Icons.support_agent_rounded,
        color: AppColors.purple,
        tabIndex: 3,
        priority: 7,
      ),
    );
  }

  final profileOk = await MemberProfileService.isProfileComplete(memberId);
  if (!profileOk) {
    notifications.add(
      const MemberNotification(
        id: 'profile_incomplete',
        type: MemberNotificationType.profile,
        title: 'Profil incomplet',
        body: 'Complétez objectif et antécédents pour de meilleures prédictions IA.',
        icon: Icons.person_outline_rounded,
        color: AppColors.blue,
        tabIndex: 2,
        priority: 6,
      ),
    );
  }

  try {
    final proposals = await WorkoutPlanService.fetchPendingProposals(memberId);
    for (final p in proposals) {
      final name = p['displayName']?.toString() ?? 'Plan proposé';
      final id = p['proposalId']?.toString() ?? name;
      notifications.add(
        MemberNotification(
          id: 'proposal_$id',
          type: MemberNotificationType.coachProposal,
          title: 'Proposition du coach',
          body: 'Acceptez ou refusez : $name',
          icon: Icons.fitness_center_rounded,
          color: AppColors.orange,
          tabIndex: 2,
          priority: 12,
        ),
      );
    }
  } catch (_) {}

  try {
    final unseen = await PlanOffersTracker.getUnseenOffers(memberId);
    if (unseen.isNotEmpty) {
      final count = unseen.length;
      final hasCustom = unseen.any((p) => p.isCustom);
      notifications.add(
        MemberNotification(
          id: 'new_plans',
          type: MemberNotificationType.newPlanOffer,
          title: hasCustom ? 'Nouvelle offre disponible' : 'Nouveaux plans',
          body: count == 1
              ? 'Découvrez : ${unseen.first.displayName}'
              : '$count offres à consulter',
          icon: Icons.local_offer_rounded,
          color: AppColors.orange,
          priority: 11,
        ),
      );
    }
  } catch (_) {}

  try {
    final recovery = await MuscleRecoveryService.getRecoveryStatus(memberId);
    final critical = (recovery['criticalMuscles'] as List?)?.length ?? 0;
    if (critical > 0) {
      notifications.add(
        MemberNotification(
          id: 'recovery_critical',
          type: MemberNotificationType.recovery,
          title: 'Récupération musculaire',
          body: '$critical muscle${critical > 1 ? 's' : ''} en récupération critique.',
          icon: Icons.healing_rounded,
          color: AppColors.red,
          tabIndex: 0,
          priority: 5,
        ),
      );
    }
  } catch (_) {}

  notifications.sort((a, b) => b.priority.compareTo(a.priority));
  return notifications;
});

final memberNotificationCountProvider = Provider.family<int, int>((ref, memberId) {
  final async = ref.watch(memberNotificationsProvider(memberId));
  return async.maybeWhen(data: (list) => list.length, orElse: () => 0);
});
