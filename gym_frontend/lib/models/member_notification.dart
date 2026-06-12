import 'package:flutter/material.dart';

enum MemberNotificationType {
  subscription,
  messageCoach,
  messageAdmin,
  profile,
  recovery,
  newPlanOffer,
  coachProposal,
}

enum MemberNotificationGroup {
  urgent,
  training,
  messages,
  account,
}

extension MemberNotificationTypeX on MemberNotificationType {
  MemberNotificationGroup get group {
    switch (this) {
      case MemberNotificationType.subscription:
        return MemberNotificationGroup.urgent;
      case MemberNotificationType.coachProposal:
      case MemberNotificationType.newPlanOffer:
      case MemberNotificationType.recovery:
        return MemberNotificationGroup.training;
      case MemberNotificationType.messageCoach:
      case MemberNotificationType.messageAdmin:
        return MemberNotificationGroup.messages;
      case MemberNotificationType.profile:
        return MemberNotificationGroup.account;
    }
  }
}

class MemberNotification {
  final String id;
  final MemberNotificationType type;
  final String title;
  final String body;
  final IconData icon;
  final Color color;
  final int? tabIndex;
  final int priority;

  const MemberNotification({
    required this.id,
    required this.type,
    required this.title,
    required this.body,
    required this.icon,
    required this.color,
    this.tabIndex,
    this.priority = 0,
  });
}
