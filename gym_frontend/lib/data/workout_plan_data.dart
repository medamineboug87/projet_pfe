/// Catalogue local de secours (aligné sur le backend `workout_plan_templates`).
abstract final class WorkoutPlanData {
  static const plans = <Map<String, dynamic>>[
    {
      'planKey': 'PUSH_PULL_LEGS',
      'name': 'Push/Pull/Legs',
      'level': 'Intermédiaire',
      'days': 6,
      'description':
          'Sépare les mouvements poussés, tirés et jambes pour une récupération optimale.',
      'schedule': {
        'Lundi': {'type': 'PUSH', 'muscles': 'Pectoraux + Épaules + Triceps'},
        'Mardi': {'type': 'PULL', 'muscles': 'Dorsaux + Biceps'},
        'Mercredi': {'type': 'REPOS', 'muscles': ''},
        'Jeudi': {
          'type': 'LEGS',
          'muscles': 'Quadriceps + Ischio-jambiers + Fessiers',
        },
        'Vendredi': {'type': 'PUSH', 'muscles': 'Pectoraux + Épaules + Triceps'},
        'Samedi': {'type': 'PULL', 'muscles': 'Dorsaux + Biceps'},
        'Dimanche': {'type': 'REPOS', 'muscles': ''},
      },
      'benefits': 'Chaque muscle 2×/semaine — récupération optimisée.',
    },
    {
      'planKey': 'UPPER_LOWER',
      'name': 'Upper/Lower',
      'level': 'Débutant',
      'days': 4,
      'description': 'Alterne haut et bas du corps.',
      'schedule': {
        'Lundi': {
          'type': 'UPPER',
          'muscles': 'Pectoraux + Dorsaux + Épaules + Biceps + Triceps',
        },
        'Mardi': {
          'type': 'LOWER',
          'muscles': 'Quadriceps + Ischio-jambiers + Fessiers + Mollets',
        },
        'Mercredi': {'type': 'REPOS', 'muscles': ''},
        'Jeudi': {
          'type': 'UPPER',
          'muscles': 'Pectoraux + Dorsaux + Épaules + Biceps + Triceps',
        },
        'Vendredi': {
          'type': 'LOWER',
          'muscles': 'Quadriceps + Ischio-jambiers + Fessiers + Mollets',
        },
        'Samedi': {'type': 'REPOS', 'muscles': ''},
        'Dimanche': {'type': 'REPOS', 'muscles': ''},
      },
      'benefits': 'Idéal pour débuter avec une récupération simple.',
    },
    {
      'planKey': 'FULL_BODY',
      'name': 'Full Body',
      'level': 'Débutant',
      'days': 3,
      'description': 'Corps entier à chaque séance.',
      'schedule': {
        'Lundi': {'type': 'FULL BODY', 'muscles': 'Pectoraux + Dorsaux + Quadriceps'},
        'Mardi': {'type': 'REPOS', 'muscles': ''},
        'Mercredi': {
          'type': 'FULL BODY',
          'muscles': 'Pectoraux + Dorsaux + Quadriceps',
        },
        'Jeudi': {'type': 'REPOS', 'muscles': ''},
        'Vendredi': {
          'type': 'FULL BODY',
          'muscles': 'Pectoraux + Dorsaux + Quadriceps',
        },
        'Samedi': {'type': 'REPOS', 'muscles': ''},
        'Dimanche': {'type': 'REPOS', 'muscles': ''},
      },
      'benefits': 'Peu de jours, efficacité maximale.',
    },
    {
      'planKey': 'FOUR_DAY_SPLIT',
      'name': '4-Day Split',
      'level': 'Avancé',
      'days': 4,
      'description': 'Split spécialisé sur 4 jours.',
      'schedule': {
        'Lundi': {'type': 'POITRINE', 'muscles': 'Pectoraux + Triceps'},
        'Mardi': {'type': 'DOS', 'muscles': 'Dorsaux + Biceps'},
        'Mercredi': {'type': 'REPOS', 'muscles': ''},
        'Jeudi': {
          'type': 'JAMBES',
          'muscles': 'Quadriceps + Ischio-jambiers + Fessiers + Mollets',
        },
        'Vendredi': {'type': 'ÉPAULES', 'muscles': 'Épaules + Trapèzes'},
        'Samedi': {'type': 'REPOS', 'muscles': ''},
        'Dimanche': {'type': 'REPOS', 'muscles': ''},
      },
      'benefits': 'Volume élevé par groupe musculaire.',
    },
  ];

  static const _dayNames = [
    'Lundi',
    'Mardi',
    'Mercredi',
    'Jeudi',
    'Vendredi',
    'Samedi',
    'Dimanche',
  ];

  static String todayFrench() => _dayNames[DateTime.now().weekday - 1];

  static List<String> get frenchDayNames => List.unmodifiable(_dayNames);

  static int dayIndex(String dayLabel) => _dayNames.indexOf(dayLabel);

  static String dayAtOffset(int offsetFromToday) {
    final idx = (DateTime.now().weekday - 1 + offsetFromToday) % 7;
    return _dayNames[idx];
  }

  static Map<String, dynamic>? planByKey(String key) {
    for (final p in plans) {
      if (p['planKey'] == key) return p;
    }
    return null;
  }

  static Map<String, dynamic>? planByName(String name) {
    for (final p in plans) {
      if (p['name'] == name) return p;
    }
    return null;
  }

  static List<Map<String, dynamic>> plansWithKeys() =>
      plans.map((p) => Map<String, dynamic>.from(p)).toList();
}
