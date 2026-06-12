package com.example.project_backend.Entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;
import java.util.List;

/**
 * Profil médical et sportif étendu d'un membre.
 * Niveau 3 — Nouvelle entité (relation One-to-One avec Member).
 */
@Entity
@Table(name = "member_profiles")
public class MemberProfile {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    // ── Relation 1-1 avec Member ──
    @OneToOne
    @JoinColumn(name = "member_id", nullable = false, unique = true)
    private Member member;

    // ─────────────────────────────────────────────
    // OBJECTIF PRINCIPAL
    // Valeurs : WEIGHT_LOSS | MUSCLE_GAIN | ENDURANCE | TONING | GENERAL_FITNESS
    // ─────────────────────────────────────────────
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private FitnessGoal primaryGoal = FitnessGoal.GENERAL_FITNESS;

    // Objectif secondaire (optionnel)
    @Enumerated(EnumType.STRING)
    private FitnessGoal secondaryGoal;

    // ─────────────────────────────────────────────
    // NIVEAU DÉCLARÉ PAR LE MEMBRE
    // Valeurs : BEGINNER | INTERMEDIATE | ADVANCED | ATHLETE
    // ─────────────────────────────────────────────
    @Enumerated(EnumType.STRING)
    @Column(nullable = false)
    private FitnessLevel selfDeclaredLevel = FitnessLevel.BEGINNER;

    // ─────────────────────────────────────────────
    // ANTÉCÉDENTS MÉDICAUX (texte libre + champs structurés)
    // ─────────────────────────────────────────────

    // Conditions médicales (CSV de codes prédéfinis : "DIABETES,HYPERTENSION,ASTHMA")
    // Valeurs possibles : DIABETES | HYPERTENSION | ASTHMA | HEART_DISEASE |
    //   ARTHRITIS | HERNIATED_DISC | OBESITY | NONE
    @Column(length = 500)
    private String medicalConditions;

    // ─────────────────────────────────────────────
    // BLESSURES ACTUELLES (CSV de zones prédéfinies)
    // Mêmes valeurs que chronicPainZones :
    //   NECK | LOWER_BACK | UPPER_BACK | LEFT_SHOULDER | RIGHT_SHOULDER |
    //   LEFT_KNEE | RIGHT_KNEE | LEFT_ANKLE | RIGHT_ANKLE | LEFT_HIP |
    //   RIGHT_HIP | LEFT_ELBOW | RIGHT_ELBOW | WRISTS | NONE
    // ─────────────────────────────────────────────
    @Column(length = 500)
    private String currentInjuries;

    // ─────────────────────────────────────────────
    // ZONES DE DOULEUR CHRONIQUE
    // Stockées comme liste de zones séparées par virgules
    // Valeurs possibles : NECK | LOWER_BACK | UPPER_BACK | LEFT_SHOULDER |
    //   RIGHT_SHOULDER | LEFT_KNEE | RIGHT_KNEE | LEFT_ANKLE | RIGHT_ANKLE |
    //   LEFT_HIP | RIGHT_HIP | LEFT_ELBOW | RIGHT_ELBOW | WRISTS | NONE
    // ─────────────────────────────────────────────
    @Column(length = 500)
    private String chronicPainZones; // ex: "LOWER_BACK,LEFT_KNEE"

    // Intensité moyenne de la douleur chronique (0-10, 0 = aucune)
    private Integer chronicPainIntensity = 0;

    // ─────────────────────────────────────────────
    // STYLE DE VIE & RÉCUPÉRATION
    // ─────────────────────────────────────────────

    // Heures de sommeil moyennes par nuit (influencent la récupération IA)
    private Double avgSleepHours = 7.0;

    // Niveau de stress chronique déclaré (1=très faible, 10=très élevé)
    private Integer stressLevel = 5;

    // ─────────────────────────────────────────────
    // EXERCICES INTERDITS
    // CSV d'IDs d'exercices issus du catalogue géré par l'admin
    // (table exercises). Ex : "12,47,103"
    // L'application filtre ces exercices lors du démarrage d'une séance.
    // ─────────────────────────────────────────────
    @Column(length = 500)
    private String forbiddenExerciseIds;

    // ─────────────────────────────────────────────
    // MÉTADONNÉES
    // ─────────────────────────────────────────────
    private LocalDateTime createdAt;
    private LocalDateTime updatedAt;

    // Profil complet (true = toutes les infos importantes ont été remplies)
    private Boolean isComplete = false;

    @PrePersist
    public void prePersist() {
        this.createdAt = LocalDateTime.now();
        this.updatedAt = LocalDateTime.now();
    }

    @PreUpdate
    public void preUpdate() {
        this.updatedAt = LocalDateTime.now();
        this.isComplete = computeIsComplete();
    }

    /**
     * Le profil est considéré "complet" si les champs essentiels sont renseignés.
     */
    private boolean computeIsComplete() {
        return primaryGoal != null
                && selfDeclaredLevel != null
                && chronicPainZones != null
                && !chronicPainZones.isBlank()
                && avgSleepHours != null;
        // stressLevel : plus demandé au membre (défaut 5)
    }

    // ─────────────────────────────────────────────
    // ÉNUMÉRATIONS
    // ─────────────────────────────────────────────

    public enum FitnessGoal {
        WEIGHT_LOSS,        // Perte de poids
        MUSCLE_GAIN,        // Prise de masse musculaire
        ENDURANCE,          // Amélioration de l'endurance cardiovasculaire
        TONING,             // Tonification / remodelage corporel
        GENERAL_FITNESS,    // Bien-être général
        REHABILITATION,     // Rééducation / récupération post-blessure
        PERFORMANCE         // Performance sportive compétitive
    }

    public enum FitnessLevel {
        BEGINNER,       // Débutant (0-1 an d'expérience)
        INTERMEDIATE,   // Intermédiaire (1-3 ans)
        ADVANCED,       // Avancé (3-5 ans)
        ATHLETE         // Athlète / compétiteur (5+ ans)
    }

    // ─────────────────────────────────────────────
    // GETTERS & SETTERS
    // ─────────────────────────────────────────────

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }

    public Member getMember() { return member; }
    public void setMember(Member member) { this.member = member; }

    public FitnessGoal getPrimaryGoal() { return primaryGoal; }
    public void setPrimaryGoal(FitnessGoal primaryGoal) { this.primaryGoal = primaryGoal; }

    public FitnessGoal getSecondaryGoal() { return secondaryGoal; }
    public void setSecondaryGoal(FitnessGoal secondaryGoal) { this.secondaryGoal = secondaryGoal; }

    public FitnessLevel getSelfDeclaredLevel() { return selfDeclaredLevel; }
    public void setSelfDeclaredLevel(FitnessLevel selfDeclaredLevel) { this.selfDeclaredLevel = selfDeclaredLevel; }

    public String getMedicalConditions() { return medicalConditions; }
    public void setMedicalConditions(String medicalConditions) { this.medicalConditions = medicalConditions; }

    public String getCurrentInjuries() { return currentInjuries; }
    public void setCurrentInjuries(String currentInjuries) { this.currentInjuries = currentInjuries; }

    public String getChronicPainZones() { return chronicPainZones; }
    public void setChronicPainZones(String chronicPainZones) { this.chronicPainZones = chronicPainZones; }

    public Integer getChronicPainIntensity() { return chronicPainIntensity; }
    public void setChronicPainIntensity(Integer chronicPainIntensity) { this.chronicPainIntensity = chronicPainIntensity; }

    public Double getAvgSleepHours() { return avgSleepHours; }
    public void setAvgSleepHours(Double avgSleepHours) { this.avgSleepHours = avgSleepHours; }

    public Integer getStressLevel() { return stressLevel; }
    public void setStressLevel(Integer stressLevel) { this.stressLevel = stressLevel; }

    public String getForbiddenExerciseIds() { return forbiddenExerciseIds; }
    public void setForbiddenExerciseIds(String forbiddenExerciseIds) { this.forbiddenExerciseIds = forbiddenExerciseIds; }

    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }

    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }

    public Boolean getIsComplete() { return isComplete; }
    public void setIsComplete(Boolean isComplete) { this.isComplete = isComplete; }
}
