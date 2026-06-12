package com.example.project_backend.Service;

import com.example.project_backend.Entity.Exercise;
import com.example.project_backend.Entity.Member;
import com.example.project_backend.Entity.MemberProfile;
import com.example.project_backend.Repository.ExerciseRepository;
import com.example.project_backend.Repository.MemberProfileRepository;
import com.example.project_backend.Repository.MemberRepository;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.LocalDateTime;
import java.util.*;
import java.util.stream.Collectors;

@Service
public class MemberProfileService {

    private final MemberProfileRepository profileRepository;
    private final MemberRepository memberRepository;
    private final ExerciseRepository exerciseRepository;

    public MemberProfileService(MemberProfileRepository profileRepository,
                                MemberRepository memberRepository,
                                ExerciseRepository exerciseRepository) {
        this.profileRepository = profileRepository;
        this.memberRepository  = memberRepository;
        this.exerciseRepository = exerciseRepository;
    }

    // ── GET profil IA (crée un profil vide si inexistant) ──
    @Transactional
    public MemberProfile getOrCreateProfile(Long memberId) {
        return profileRepository.findByMemberId(memberId)
                .orElseGet(() -> {
                    Member member = memberRepository.findById(memberId)
                            .orElseThrow(() -> new RuntimeException("Member not found: " + memberId));
                    MemberProfile profile = new MemberProfile();
                    profile.setMember(member);
                    return profileRepository.save(profile);
                });
    }

    // ── GET profil (null si inexistant) ──
    public Optional<MemberProfile> getProfile(Long memberId) {
        return profileRepository.findByMemberId(memberId);
    }

    // ── CREATE ou UPDATE profil ──
    @Transactional
    public MemberProfile saveProfile(Long memberId, Map<String, Object> data) {
        MemberProfile profile = getOrCreateProfile(memberId);
        applyData(profile, data);
        profile.setUpdatedAt(LocalDateTime.now());
        return profileRepository.save(profile);
    }

    // ── DELETE profil ──
    @Transactional
    public void deleteProfile(Long memberId) {
        profileRepository.deleteByMemberId(memberId);
    }

    // ─────────────────────────────────────────────
    // HELPER : Applique les champs de la requête sur l'entité
    // ─────────────────────────────────────────────
    private void applyData(MemberProfile profile, Map<String, Object> data) {

        if (data.containsKey("primaryGoal") && data.get("primaryGoal") != null) {
            profile.setPrimaryGoal(
                    MemberProfile.FitnessGoal.valueOf((String) data.get("primaryGoal")));
        }
        if (data.containsKey("secondaryGoal")) {
            String sg = (String) data.get("secondaryGoal");
            profile.setSecondaryGoal(sg != null && !sg.isBlank()
                    ? MemberProfile.FitnessGoal.valueOf(sg) : null);
        }
        if (data.containsKey("selfDeclaredLevel") && data.get("selfDeclaredLevel") != null) {
            profile.setSelfDeclaredLevel(
                    MemberProfile.FitnessLevel.valueOf((String) data.get("selfDeclaredLevel")));
        }
        if (data.containsKey("medicalConditions")) {
            profile.setMedicalConditions((String) data.get("medicalConditions"));
        }
        if (data.containsKey("currentInjuries")) {
            profile.setCurrentInjuries((String) data.get("currentInjuries"));
        }
        if (data.containsKey("chronicPainZones")) {
            profile.setChronicPainZones((String) data.get("chronicPainZones"));
        }
        if (data.containsKey("chronicPainIntensity") && data.get("chronicPainIntensity") != null) {
            profile.setChronicPainIntensity(((Number) data.get("chronicPainIntensity")).intValue());
        }
        if (data.containsKey("avgSleepHours") && data.get("avgSleepHours") != null) {
            profile.setAvgSleepHours(((Number) data.get("avgSleepHours")).doubleValue());
        }
        if (data.containsKey("stressLevel") && data.get("stressLevel") != null) {
            profile.setStressLevel(((Number) data.get("stressLevel")).intValue());
        }
        if (data.containsKey("forbiddenExerciseIds")) {
            profile.setForbiddenExerciseIds((String) data.get("forbiddenExerciseIds"));
        }
    }

    // ─────────────────────────────────────────────
    // MÉTHODE UTILITAIRE : sérialiser en Map pour l'API et l'IA
    // Utilisée par AIService pour enrichir les prédictions
    // ─────────────────────────────────────────────
    public Map<String, Object> toMap(MemberProfile p) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("id",                          p.getId());
        m.put("primaryGoal",                 p.getPrimaryGoal() != null ? p.getPrimaryGoal().name() : null);
        m.put("primaryGoalLabel",            goalLabel(p.getPrimaryGoal()));
        m.put("secondaryGoal",               p.getSecondaryGoal() != null ? p.getSecondaryGoal().name() : null);
        m.put("selfDeclaredLevel",           p.getSelfDeclaredLevel() != null ? p.getSelfDeclaredLevel().name() : null);
        m.put("selfDeclaredLevelLabel",      levelLabel(p.getSelfDeclaredLevel()));
        m.put("medicalConditions",           p.getMedicalConditions());
        m.put("medicalConditionsLabels",     resolveMedicalConditionLabels(p.getMedicalConditions()));
        m.put("currentInjuries",             p.getCurrentInjuries());
        m.put("currentInjuriesLabels",       resolveZoneLabels(p.getCurrentInjuries()));
        m.put("chronicPainZones",            p.getChronicPainZones());
        m.put("chronicPainIntensity",        p.getChronicPainIntensity());
        m.put("avgSleepHours",               p.getAvgSleepHours());
        m.put("stressLevel",                 p.getStressLevel());
        m.put("forbiddenExerciseIds",        p.getForbiddenExerciseIds());
        m.put("forbiddenExercises",          resolveForbiddenExercises(p.getForbiddenExerciseIds()));
        m.put("isComplete",                  p.getIsComplete());
        m.put("createdAt",                   p.getCreatedAt());
        m.put("updatedAt",                   p.getUpdatedAt());

        // ── Champs calculés pour l'IA ──
        m.put("hasChroniPain",               hasChroniPain(p));
        m.put("hasCurrentInjury",            p.getCurrentInjuries() != null && !p.getCurrentInjuries().isBlank());
        m.put("isHighStress",                p.getStressLevel() != null && p.getStressLevel() >= 7);
        m.put("isPoorSleeper",               p.getAvgSleepHours() != null && p.getAvgSleepHours() < 6.0);
        m.put("goalRiskMultiplier",          goalRiskMultiplier(p.getPrimaryGoal()));
        m.put("chronicPainRiskMultiplier",   chronicPainRiskMultiplier(p));
        m.put("recoveryMultiplier",          recoveryMultiplier(p));

        return m;
    }

    // ── Multiplicateur de risque selon l'objectif ──
    // Un objectif "performance" ou "muscle_gain" pousse à l'effort extrême → plus de risques
    public double goalRiskMultiplier(MemberProfile.FitnessGoal goal) {
        if (goal == null) return 1.0;
        return switch (goal) {
            case PERFORMANCE    -> 1.3;
            case MUSCLE_GAIN    -> 1.15;
            case ENDURANCE      -> 1.1;
            case REHABILITATION -> 0.7;  // Rééducation : on protège
            case WEIGHT_LOSS    -> 1.0;
            case TONING         -> 0.9;
            case GENERAL_FITNESS -> 1.0;
        };
    }

    // ── Multiplicateur de récupération selon style de vie ──
    // Mauvais sommeil + stress élevé = récupération ralentie
    public double recoveryMultiplier(MemberProfile p) {
        double mult = 1.0;
        if (p.getAvgSleepHours() != null && p.getAvgSleepHours() < 6.0) mult += 0.3;
        else if (p.getAvgSleepHours() != null && p.getAvgSleepHours() < 7.0) mult += 0.15;
        if (p.getStressLevel() != null && p.getStressLevel() >= 8) mult += 0.25;
        else if (p.getStressLevel() != null && p.getStressLevel() >= 6) mult += 0.1;
        return Math.min(2.0, mult);
    }

    // ── Multiplicateur de risque selon douleurs chroniques ──
    public double chronicPainRiskMultiplier(MemberProfile p) {
        if (!hasChroniPain(p)) return 1.0;
        int intensity = p.getChronicPainIntensity() != null ? p.getChronicPainIntensity() : 0;
        if (intensity >= 7) return 1.4;
        if (intensity >= 4) return 1.2;
        return 1.1;
    }

    private boolean hasChroniPain(MemberProfile p) {
        return p.getChronicPainZones() != null
                && !p.getChronicPainZones().isBlank()
                && !p.getChronicPainZones().equalsIgnoreCase("NONE");
    }

    private String goalLabel(MemberProfile.FitnessGoal g) {
        if (g == null) return "Non défini";
        return switch (g) {
            case WEIGHT_LOSS     -> "Perte de poids";
            case MUSCLE_GAIN     -> "Prise de masse";
            case ENDURANCE       -> "Endurance";
            case TONING          -> "Tonification";
            case GENERAL_FITNESS -> "Bien-être général";
            case REHABILITATION  -> "Rééducation";
            case PERFORMANCE     -> "Performance sportive";
        };
    }

    private String levelLabel(MemberProfile.FitnessLevel l) {
        if (l == null) return "Non défini";
        return switch (l) {
            case BEGINNER     -> "Débutant";
            case INTERMEDIATE -> "Intermédiaire";
            case ADVANCED     -> "Avancé";
            case ATHLETE      -> "Athlète";
        };
    }

    // ─────────────────────────────────────────────
    // RÉSOLUTION CSV → LIBELLÉS HUMAINS
    // ─────────────────────────────────────────────

    /**
     * Convertit le CSV des zones blessées (NECK, LEFT_KNEE…) en libellés FR.
     * Liste alignée avec /profile/config et chronicPainZones.
     */
    public List<String> resolveZoneLabels(String csv) {
        if (csv == null || csv.isBlank() || csv.equalsIgnoreCase("NONE")) return List.of();
        return Arrays.stream(csv.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .map(this::zoneLabel)
                .filter(Objects::nonNull)
                .collect(Collectors.toList());
    }

    private String zoneLabel(String zone) {
        return switch (zone.toUpperCase()) {
            case "NECK"           -> "Nuque / Cou";
            case "LOWER_BACK"     -> "Bas du dos";
            case "UPPER_BACK"     -> "Haut du dos";
            case "LEFT_SHOULDER"  -> "Épaule gauche";
            case "RIGHT_SHOULDER" -> "Épaule droite";
            case "LEFT_KNEE"      -> "Genou gauche";
            case "RIGHT_KNEE"     -> "Genou droit";
            case "LEFT_ANKLE"     -> "Cheville gauche";
            case "RIGHT_ANKLE"    -> "Cheville droite";
            case "LEFT_HIP"       -> "Hanche gauche";
            case "RIGHT_HIP"      -> "Hanche droite";
            case "LEFT_ELBOW"     -> "Coude gauche";
            case "RIGHT_ELBOW"    -> "Coude droit";
            case "WRISTS"         -> "Poignets";
            case "NONE"           -> null;
            default               -> null;
        };
    }

    /**
     * Convertit le CSV des conditions médicales (DIABETES, HYPERTENSION…) en libellés FR.
     */
    public List<String> resolveMedicalConditionLabels(String csv) {
        if (csv == null || csv.isBlank() || csv.equalsIgnoreCase("NONE")) return List.of();
        return Arrays.stream(csv.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .map(this::medicalConditionLabel)
                .filter(Objects::nonNull)
                .collect(Collectors.toList());
    }

    private String medicalConditionLabel(String code) {
        return switch (code.toUpperCase()) {
            case "DIABETES"        -> "Diabète";
            case "HYPERTENSION"    -> "Hypertension";
            case "ASTHMA"          -> "Asthme";
            case "HEART_DISEASE"   -> "Maladie cardiaque";
            case "ARTHRITIS"       -> "Arthrose / Arthrite";
            case "HERNIATED_DISC"  -> "Hernie discale";
            case "OBESITY"         -> "Obésité sévère";
            case "NONE"            -> null;
            default                -> null;
        };
    }

    /**
     * Charge les exercices interdits par le membre depuis le catalogue admin.
     * Retourne une liste de Map (id, name, muscleName) directement consommable par l'API.
     */
    public List<Map<String, Object>> resolveForbiddenExercises(String csv) {
        if (csv == null || csv.isBlank()) return List.of();

        List<Long> ids = Arrays.stream(csv.split(","))
                .map(String::trim)
                .filter(s -> !s.isBlank())
                .map(s -> {
                    try { return Long.parseLong(s); }
                    catch (NumberFormatException e) { return null; }
                })
                .filter(Objects::nonNull)
                .toList();

        if (ids.isEmpty()) return List.of();

        List<Exercise> exercises = exerciseRepository.findAllById(ids);
        return exercises.stream()
                .map(e -> {
                    Map<String, Object> m = new LinkedHashMap<>();
                    m.put("id",         e.getId());
                    m.put("name",       e.getName());
                    m.put("muscleName", e.getMuscleName());
                    return m;
                })
                .collect(Collectors.toList());
    }

    /**
     * Renvoie la liste des IDs d'exercices interdits pour un membre.
     * Utilisé par le filtre du sélecteur d'exercices côté front.
     */
    public Set<Long> getForbiddenExerciseIdSet(Long memberId) {
        return profileRepository.findByMemberId(memberId)
                .map(MemberProfile::getForbiddenExerciseIds)
                .filter(s -> s != null && !s.isBlank())
                .map(csv -> Arrays.stream(csv.split(","))
                        .map(String::trim)
                        .filter(s -> !s.isBlank())
                        .map(s -> {
                            try { return Long.parseLong(s); }
                            catch (NumberFormatException e) { return null; }
                        })
                        .filter(Objects::nonNull)
                        .collect(Collectors.toSet()))
                .orElse(Collections.emptySet());
    }
}
