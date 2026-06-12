/// Constantes partagées — ressenti séance & profil sommeil.
abstract final class FeedbackConstants {
  // ── Sommeil (profil : habitude ; séance : nuit dernière) ──
  static const sleepBands = [
    {'id': 'LESS_6', 'label': 'Moins de 6 h', 'hours': 5.5},
    {'id': 'SLEEP_6_7', 'label': '6 à 7 h', 'hours': 6.5},
    {'id': 'SLEEP_7_8', 'label': '7 à 8 h', 'hours': 7.5},
    {'id': 'MORE_8', 'label': 'Plus de 8 h', 'hours': 8.5},
  ];

  static String sleepBandFromHours(double hours) {
    if (hours < 6) return 'LESS_6';
    if (hours < 7) return 'SLEEP_6_7';
    if (hours <= 8) return 'SLEEP_7_8';
    return 'MORE_8';
  }

  static double hoursFromSleepBand(String band) {
    for (final b in sleepBands) {
      if (b['id'] == band) return b['hours'] as double;
    }
    return 7.5;
  }

  static String sleepBandLabel(String band) {
    for (final b in sleepBands) {
      if (b['id'] == band) return b['label'] as String;
    }
    return band;
  }

  // ── Douleur post-séance ──
  static const painSeverities = [
    {'id': 'NONE', 'label': 'Aucune gêne'},
    {'id': 'MILD', 'label': 'Légère'},
    {'id': 'MODERATE', 'label': 'Modérée'},
    {'id': 'SEVERE', 'label': 'Importante'},
  ];

  static int painLevelFromSeverity(String severity) {
    switch (severity) {
      case 'MILD':
        return 3;
      case 'MODERATE':
        return 6;
      case 'SEVERE':
        return 9;
      default:
        return 0;
    }
  }

  static String painSeverityLabel(String id) {
    for (final p in painSeverities) {
      if (p['id'] == id) return p['label'] as String;
    }
    return id;
  }

  static const painTimings = [
    {'id': 'DURING', 'label': 'Pendant l\'effort'},
    {'id': 'END', 'label': 'En fin de séance'},
    {'id': 'NEXT_DAY', 'label': 'Plutôt le lendemain'},
  ];

  static String painTimingLabel(String id) {
    for (final t in painTimings) {
      if (t['id'] == id) return t['label'] as String;
    }
    return id;
  }

  // ── Ressenti global après séance ──
  static const sessionFeelings = [
    {'id': 'GREAT', 'label': 'Très bien', 'emoji': '😄'},
    {'id': 'GOOD', 'label': 'Bien', 'emoji': '🙂'},
    {'id': 'TIRED_OK', 'label': 'Fatigué mais OK', 'emoji': '😮‍💨'},
    {'id': 'DISCOMFORT', 'label': 'Gêné', 'emoji': '😐'},
    {'id': 'PAIN', 'label': 'Douleur', 'emoji': '😣'},
  ];

  static String sessionFeelingLabel(String id) {
    for (final f in sessionFeelings) {
      if (f['id'] == id) return f['label'] as String;
    }
    return id;
  }

  /// Multiplicateur ressenti (aligné heuristique Java).
  /// Résumé affichage historique / coach.
  static String sessionFeedbackSummary(Map<String, dynamic> session) {
    final parts = <String>[];
    final rpe = session['perceivedExertion'] ?? session['intensity'];
    if (rpe != null) parts.add('RPE $rpe/10');

    final feeling = session['sessionFeeling'] as String?;
    if (feeling != null && feeling.isNotEmpty) {
      parts.add(sessionFeelingLabel(feeling));
    }

    final sleep = session['lastNightSleep'] as String?;
    if (sleep != null && sleep.isNotEmpty) {
      parts.add('Nuit: ${sleepBandLabel(sleep)}');
    }

    final sev = session['painSeverity'] as String?;
    if (sev != null && sev != 'NONE') {
      final zone = session['painZone'] as String? ?? '';
      final timing = session['painTiming'] as String?;
      var pain = painSeverityLabel(sev);
      if (zone.isNotEmpty) pain += ' • $zone';
      if (timing != null && timing.isNotEmpty) {
        pain += ' • ${painTimingLabel(timing)}';
      }
      parts.add(pain);
    } else {
      final pl = session['painLevel'] as int? ?? 0;
      if (pl > 0) parts.add('Gêne $pl/10');
    }

    return parts.isEmpty ? '—' : parts.join(' · ');
  }

  static double feelingMultiplier(String feeling) {
    switch (feeling) {
      case 'GREAT':
        return 0.92;
      case 'GOOD':
        return 1.0;
      case 'TIRED_OK':
        return 1.08;
      case 'DISCOMFORT':
        return 1.15;
      case 'PAIN':
        return 1.25;
      default:
        return 1.0;
    }
  }
}
