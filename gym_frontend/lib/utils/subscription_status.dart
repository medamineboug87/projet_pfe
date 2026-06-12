// lib/utils/subscription_status.dart
//
// Référentiel centralisé des statuts d'abonnement et de plans.
// Source unique pour les libellés FR affichés dans toute l'app.

class SubscriptionStatus {
  /// Libellé français d'un statut d'abonnement.
  /// Reconnaît aussi 'ALL' pour les filtres.
  static String label(String? status) {
    return switch (status?.toUpperCase()) {
      'ALL' => 'Tous',
      'ACTIVE' => 'Actif',
      'PENDING' => 'En attente',
      'SUSPENDED' => 'Suspendu',
      'CANCELLED' => 'Annulé',
      'EXPIRED' => 'Expiré',
      _ => status ?? '—',
    };
  }
}

class WorkoutPlanStatus {
  /// Libellé français du statut d'une proposition de plan.
  static String label(String? status) {
    return switch (status?.toUpperCase()) {
      'PENDING' => 'En attente',
      'ACCEPTED' => 'Accepté',
      'REJECTED' => 'Refusé',
      'CANCELLED' => 'Annulé',
      _ => status ?? '—',
    };
  }

  /// Libellé français du type de plan (STANDARD/CUSTOM).
  static String typeLabel(String? type) {
    return switch (type?.toUpperCase()) {
      'STANDARD' => 'Plan standard',
      'CUSTOM' => 'Plan personnalisé',
      _ => type ?? '—',
    };
  }

  /// Libellé français du type de séance (UPPER, PUSH, REPOS, etc.).
  static String sessionTypeLabel(String? type) {
    return switch (type?.toUpperCase()) {
      'REPOS' => 'Repos',
      'UPPER' => 'Haut du corps',
      'LOWER' => 'Bas du corps',
      'PUSH' => 'Pousser (Push)',
      'PULL' => 'Tirer (Pull)',
      'LEGS' => 'Jambes',
      'FULL BODY' || 'FULL_BODY' => 'Full body',
      'CARDIO' => 'Cardio',
      _ => type ?? '—',
    };
  }
}
