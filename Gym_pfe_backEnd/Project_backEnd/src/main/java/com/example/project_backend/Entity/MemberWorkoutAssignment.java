package com.example.project_backend.Entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "member_workout_assignments")
public class MemberWorkoutAssignment {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @OneToOne(optional = false)
    @JoinColumn(name = "member_id", unique = true, nullable = false)
    private Member member;

    @Column(nullable = false, length = 64)
    private String planKey;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 16)
    private AssignmentSource source = AssignmentSource.SELF;

    @Column(name = "assigned_by_coach_id")
    private Long assignedByCoachId;

    @Column(length = 500)
    private String coachNotes;

    @Enumerated(EnumType.STRING)
    @Column(name = "plan_type", nullable = false, length = 16)
    private PlanType planType = PlanType.STANDARD;

    @Column(name = "custom_template_json", columnDefinition = "TEXT")
    private String customTemplateJson;

    @Column(length = 120)
    private String displayName;

    private LocalDateTime updatedAt;

    public enum AssignmentSource {
        SELF, COACH, ADMIN
    }

    public enum PlanType {
        STANDARD, CUSTOM
    }

    @PrePersist
    @PreUpdate
    void touch() {
        updatedAt = LocalDateTime.now();
    }

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }
    public Member getMember() { return member; }
    public void setMember(Member member) { this.member = member; }
    public String getPlanKey() { return planKey; }
    public void setPlanKey(String planKey) { this.planKey = planKey; }
    public AssignmentSource getSource() { return source; }
    public void setSource(AssignmentSource source) { this.source = source; }
    public Long getAssignedByCoachId() { return assignedByCoachId; }
    public void setAssignedByCoachId(Long assignedByCoachId) { this.assignedByCoachId = assignedByCoachId; }
    public String getCoachNotes() { return coachNotes; }
    public void setCoachNotes(String coachNotes) { this.coachNotes = coachNotes; }
    public PlanType getPlanType() { return planType; }
    public void setPlanType(PlanType planType) { this.planType = planType; }
    public String getCustomTemplateJson() { return customTemplateJson; }
    public void setCustomTemplateJson(String customTemplateJson) { this.customTemplateJson = customTemplateJson; }
    public String getDisplayName() { return displayName; }
    public void setDisplayName(String displayName) { this.displayName = displayName; }
    public LocalDateTime getUpdatedAt() { return updatedAt; }
    public void setUpdatedAt(LocalDateTime updatedAt) { this.updatedAt = updatedAt; }
}
