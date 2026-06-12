package com.example.project_backend.Entity;

import jakarta.persistence.*;
import java.time.LocalDateTime;

@Entity
@Table(name = "member_workout_proposals")
public class MemberWorkoutProposal {

    @Id
    @GeneratedValue(strategy = GenerationType.IDENTITY)
    private Long id;

    @ManyToOne(optional = false)
    @JoinColumn(name = "member_id", nullable = false)
    private Member member;

    @Column(length = 64)
    private String planKey;

    @Column(name = "display_name", length = 120)
    private String displayName;

    @Column(name = "custom_template_json", columnDefinition = "TEXT")
    private String customTemplateJson;

    @Enumerated(EnumType.STRING)
    @Column(name = "plan_type", nullable = false, length = 16)
    private PlanType planType = PlanType.STANDARD;

    @Enumerated(EnumType.STRING)
    @Column(nullable = false, length = 16)
    private ProposalStatus status = ProposalStatus.PENDING;

    @Column(name = "proposed_by_coach_id")
    private Long proposedByCoachId;

    @Column(length = 500)
    private String coachNotes;

    private LocalDateTime createdAt;
    private LocalDateTime respondedAt;

    public enum PlanType {
        STANDARD, CUSTOM
    }

    public enum ProposalStatus {
        PENDING, ACCEPTED, REJECTED
    }

    @PrePersist
    void onCreate() {
        createdAt = LocalDateTime.now();
    }

    public Long getId() { return id; }
    public void setId(Long id) { this.id = id; }
    public Member getMember() { return member; }
    public void setMember(Member member) { this.member = member; }
    public String getPlanKey() { return planKey; }
    public void setPlanKey(String planKey) { this.planKey = planKey; }
    public String getDisplayName() { return displayName; }
    public void setDisplayName(String displayName) { this.displayName = displayName; }
    public String getCustomTemplateJson() { return customTemplateJson; }
    public void setCustomTemplateJson(String customTemplateJson) { this.customTemplateJson = customTemplateJson; }
    public PlanType getPlanType() { return planType; }
    public void setPlanType(PlanType planType) { this.planType = planType; }
    public ProposalStatus getStatus() { return status; }
    public void setStatus(ProposalStatus status) { this.status = status; }
    public Long getProposedByCoachId() { return proposedByCoachId; }
    public void setProposedByCoachId(Long proposedByCoachId) { this.proposedByCoachId = proposedByCoachId; }
    public String getCoachNotes() { return coachNotes; }
    public void setCoachNotes(String coachNotes) { this.coachNotes = coachNotes; }
    public LocalDateTime getCreatedAt() { return createdAt; }
    public void setCreatedAt(LocalDateTime createdAt) { this.createdAt = createdAt; }
    public LocalDateTime getRespondedAt() { return respondedAt; }
    public void setRespondedAt(LocalDateTime respondedAt) { this.respondedAt = respondedAt; }
}
