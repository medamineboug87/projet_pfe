package com.example.project_backend.Service;

import com.example.project_backend.Entity.TrainingSession;

/**
 * Normalise le feedback membre (qualitatif → valeurs IA / painLevel).
 */
public final class SessionFeedbackMapper {

    private SessionFeedbackMapper() {}

    public static void normalizeOnCreate(TrainingSession session) {
        if (session.getPainSeverity() != null && !session.getPainSeverity().isBlank()) {
            session.setPainLevel(painLevelFromSeverity(session.getPainSeverity()));
            if ("NONE".equalsIgnoreCase(session.getPainSeverity())) {
                session.setPainZone(null);
                session.setPainTiming(null);
            }
        } else if (session.getPainLevel() == null) {
            session.setPainLevel(0);
        }

        if (session.getPerceivedExertion() != null) {
            int rpe = Math.max(1, Math.min(10, session.getPerceivedExertion()));
            session.setPerceivedExertion(rpe);
            session.setIntensity(rpe);
        }

        if (session.getSessionFeeling() == null || session.getSessionFeeling().isBlank()) {
            session.setSessionFeeling("GOOD");
        }
    }

    public static int painLevelFromSeverity(String severity) {
        if (severity == null) return 0;
        return switch (severity.toUpperCase()) {
            case "MILD"     -> 3;
            case "MODERATE" -> 6;
            case "SEVERE"   -> 9;
            default         -> 0;
        };
    }

    public static double sleepHoursFromBand(String band) {
        if (band == null) return 7.0;
        return switch (band.toUpperCase()) {
            case "LESS_6"    -> 5.5;
            case "SLEEP_6_7" -> 6.5;
            case "SLEEP_7_8" -> 7.5;
            case "MORE_8"    -> 8.5;
            default          -> 7.0;
        };
    }

    public static double feelingMultiplier(String feeling) {
        if (feeling == null) return 1.0;
        return switch (feeling.toUpperCase()) {
            case "GREAT"      -> 0.92;
            case "GOOD"       -> 1.0;
            case "TIRED_OK"   -> 1.08;
            case "DISCOMFORT" -> 1.15;
            case "PAIN"       -> 1.25;
            default           -> 1.0;
        };
    }

    /** Priorité : nuit dernière (séance) puis profil. */
    public static double resolveSleepHours(TrainingSession session, Double profileSleepHours) {
        if (session != null && session.getLastNightSleep() != null
                && !session.getLastNightSleep().isBlank()) {
            return sleepHoursFromBand(session.getLastNightSleep());
        }
        return profileSleepHours != null ? profileSleepHours : 7.0;
    }

    public static double sleepMultiplier(double hours) {
        if (hours < 6.0) return 1.3;
        if (hours < 7.0) return 1.15;
        return 1.0;
    }

    /** Multiplicateur fatigue/blessure selon le repos moyen entre séries (secondes). */
    public static double restMultiplier(double avgRestSeconds) {
        if (avgRestSeconds < 45) return 1.25;
        if (avgRestSeconds < 60) return 1.15;
        if (avgRestSeconds < 90) return 1.05;
        return 1.0;
    }

    /** Bonus de risque si charges lourdes avec repos trop court (par exercice). */
    public static double shortRestRiskBonus(TrainingSession session) {
        if (session == null || session.getExercises() == null) return 0.0;
        double bonus = 0.0;
        for (var ex : session.getExercises()) {
            int rest = ex.getRestSeconds() != null ? ex.getRestSeconds() : 90;
            double w = ex.getWeightKg() != null ? ex.getWeightKg() : 0;
            if (w >= 80 && rest < 90)      bonus += 0.04;
            else if (w >= 60 && rest < 60) bonus += 0.03;
            else if (w >= 40 && rest < 45) bonus += 0.02;
        }
        return Math.min(0.15, bonus);
    }
}
