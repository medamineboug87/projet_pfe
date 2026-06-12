/// Utilitaires pour comparer les dates de séances (API : LocalDate ISO).
abstract final class SessionDateHelper {
  static bool hasSessionToday(List<dynamic> sessions, [DateTime? day]) {
    final target = day ?? DateTime.now();
    for (final session in sessions) {
      if (session is! Map) continue;
      if (isSameCalendarDay(session['date'], target)) return true;
    }
    return false;
  }

  static bool isSameCalendarDay(dynamic dateValue, DateTime day) {
    final parsed = parseSessionDate(dateValue);
    if (parsed == null) return false;
    return parsed.year == day.year &&
        parsed.month == day.month &&
        parsed.day == day.day;
  }

  static DateTime? parseSessionDate(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    final text = value.toString();
    try {
      return DateTime.parse(text);
    } catch (_) {
      return null;
    }
  }
}
