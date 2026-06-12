package com.example.project_backend.Service;

import com.example.project_backend.Entity.*;
import com.example.project_backend.Repository.*;
import com.fasterxml.jackson.core.type.TypeReference;
import com.fasterxml.jackson.databind.ObjectMapper;
import jakarta.annotation.PostConstruct;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.time.DayOfWeek;
import java.time.LocalDate;
import java.util.*;

@Service
public class WorkoutPlanService {

    private final WorkoutPlanTemplateRepository templateRepository;
    private final MemberWorkoutAssignmentRepository assignmentRepository;
    private final MemberWorkoutProposalRepository proposalRepository;
    private final MemberCoachAssignmentRepository coachAssignmentRepository;
    private final MemberService memberService;
    private final CoachRepository coachRepository;
    private final ObjectMapper objectMapper = new ObjectMapper();

    private static final List<String> DAY_NAMES = List.of(
            "Lundi", "Mardi", "Mercredi", "Jeudi", "Vendredi", "Samedi", "Dimanche"
    );

    public WorkoutPlanService(
            WorkoutPlanTemplateRepository templateRepository,
            MemberWorkoutAssignmentRepository assignmentRepository,
            MemberWorkoutProposalRepository proposalRepository,
            MemberCoachAssignmentRepository coachAssignmentRepository,
            MemberService memberService,
            CoachRepository coachRepository) {
        this.templateRepository = templateRepository;
        this.assignmentRepository = assignmentRepository;
        this.proposalRepository = proposalRepository;
        this.coachAssignmentRepository = coachAssignmentRepository;
        this.memberService = memberService;
        this.coachRepository = coachRepository;
    }

    @PostConstruct
    public void seedTemplatesIfEmpty() {
        if (templateRepository.count() > 0) return;
        seedTemplate("PUSH_PULL_LEGS", "Push/Pull/Legs", buildPplJson());
        seedTemplate("UPPER_LOWER", "Upper/Lower", buildUpperLowerJson());
        seedTemplate("FULL_BODY", "Full Body", buildFullBodyJson());
        seedTemplate("FOUR_DAY_SPLIT", "4-Day Split", buildFourDayJson());
    }

    private void seedTemplate(String key, String displayName, String json) {
        WorkoutPlanTemplate t = new WorkoutPlanTemplate();
        t.setPlanKey(key);
        t.setDisplayName(displayName);
        t.setTemplateJson(json);
        t.setActive(true);
        templateRepository.save(t);
    }

    public List<Map<String, Object>> listActiveTemplates() {
        seedTemplatesIfEmpty();
        List<Map<String, Object>> out = new ArrayList<>();
        for (WorkoutPlanTemplate t : templateRepository.findByActiveTrueOrderByDisplayNameAsc()) {
            out.add(templateToMap(t));
        }
        return out;
    }

    public List<Map<String, Object>> listAllTemplatesAdmin() {
        seedTemplatesIfEmpty();
        List<Map<String, Object>> out = new ArrayList<>();
        for (WorkoutPlanTemplate t : templateRepository.findAll()) {
            Map<String, Object> m = templateToMap(t);
            m.put("id", t.getId());
            m.put("active", t.isActive());
            m.put("updatedAt", t.getUpdatedAt());
            out.add(m);
        }
        out.sort(Comparator.comparing(m -> String.valueOf(m.get("displayName"))));
        return out;
    }

    @Transactional
    public Map<String, Object> createTemplate(Map<String, Object> body) {
        String planKey = body.get("planKey") != null
                ? body.get("planKey").toString().trim().toUpperCase()
                : null;
        String displayName = body.get("displayName") != null
                ? body.get("displayName").toString().trim()
                : (body.get("name") != null ? body.get("name").toString().trim() : null);
        String templateJson = resolveTemplateJson(body);

        if (planKey == null || planKey.isBlank())
            throw new RuntimeException("planKey requis");
        if (displayName == null || displayName.isBlank())
            throw new RuntimeException("displayName requis");
        if (templateRepository.findByPlanKey(planKey).isPresent())
            throw new RuntimeException("Ce planKey existe déjà");

        WorkoutPlanTemplate t = new WorkoutPlanTemplate();
        t.setPlanKey(planKey);
        t.setDisplayName(displayName);
        t.setTemplateJson(templateJson);
        t.setActive(body.get("active") == null || Boolean.parseBoolean(body.get("active").toString()));
        templateRepository.save(t);

        Map<String, Object> m = templateToMap(t);
        m.put("id", t.getId());
        m.put("active", t.isActive());
        return m;
    }

    @Transactional
    public Map<String, Object> updateTemplate(Long id, Map<String, Object> body) {
        WorkoutPlanTemplate t = templateRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Plan introuvable"));

        if (body.get("displayName") != null) {
            t.setDisplayName(body.get("displayName").toString().trim());
        } else if (body.get("name") != null) {
            t.setDisplayName(body.get("name").toString().trim());
        }
        if (body.get("templateJson") != null || body.get("schedule") != null) {
            t.setTemplateJson(resolveTemplateJson(body));
        }
        if (body.get("active") != null) {
            t.setActive(Boolean.parseBoolean(body.get("active").toString()));
        }
        templateRepository.save(t);

        Map<String, Object> m = templateToMap(t);
        m.put("id", t.getId());
        m.put("active", t.isActive());
        return m;
    }

    @Transactional
    public void deactivateTemplate(Long id) {
        WorkoutPlanTemplate t = templateRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Plan introuvable"));
        t.setActive(false);
        templateRepository.save(t);
    }

    @Transactional
    public void activateTemplate(Long id) {
        WorkoutPlanTemplate t = templateRepository.findById(id)
                .orElseThrow(() -> new RuntimeException("Plan introuvable"));
        t.setActive(true);
        templateRepository.save(t);
    }

    public List<Map<String, Object>> listAllAssignmentsAdmin() {
        List<Map<String, Object>> out = new ArrayList<>();
        for (MemberWorkoutAssignment a : assignmentRepository.findAll()) {
            Map<String, Object> m = assignmentToMap(a);
            m.put("recordType", "ACTIVE");
            m.put("memberName", a.getMember().getFullName());
            enrichWithResponsibleCoach(a.getMember().getId(), m);
            out.add(m);
        }
        for (MemberWorkoutProposal p : proposalRepository.findByStatusOrderByCreatedAtDesc(
                MemberWorkoutProposal.ProposalStatus.PENDING)) {
            Map<String, Object> m = proposalToMap(p);
            m.put("recordType", "PROPOSAL");
            m.put("memberName", p.getMember().getFullName());
            enrichWithResponsibleCoach(p.getMember().getId(), m);
            out.add(m);
        }
        return out;
    }

    private void enrichWithResponsibleCoach(Long memberId, Map<String, Object> m) {
        coachAssignmentRepository.findByMemberId(memberId)
                .ifPresent(link -> {
                    m.put("coachId", link.getCoach().getId());
                    m.put("coachName", link.getCoach().getFullName());
                });
    }

    public long countMembersForCoach(Long coachId) {
        return coachAssignmentRepository.countByCoachId(coachId);
    }

    public List<Map<String, Object>> listPendingProposals(Long memberId) {
        return proposalRepository.findByMemberIdAndStatusOrderByCreatedAtDesc(
                        memberId, MemberWorkoutProposal.ProposalStatus.PENDING)
                .stream()
                .map(this::proposalToMap)
                .toList();
    }

    private String resolveTemplateJson(Map<String, Object> body) {
        if (body.get("templateJson") != null) {
            return body.get("templateJson").toString();
        }
        try {
            Map<String, Object> payload = new LinkedHashMap<>();
            for (String key : List.of("level", "days", "description", "benefits", "schedule")) {
                if (body.get(key) != null) payload.put(key, body.get(key));
            }
            if (payload.isEmpty()) {
                throw new RuntimeException("templateJson ou champs schedule/level requis");
            }
            return objectMapper.writeValueAsString(payload);
        } catch (Exception e) {
            throw new RuntimeException("JSON plan invalide : " + e.getMessage());
        }
    }

    public Map<String, Object> getMemberAssignment(Long memberId) {
        return assignmentRepository.findByMemberId(memberId)
                .map(this::assignmentToMap)
                .orElse(null);
    }

    /**
     * Retire le plan actif d'un membre.
     *
     * - Un coach ne peut retirer que les plans qu'il a lui-même proposés
     *   (source = COACH et assignedByCoachId = id du coach).
     * - Un admin peut retirer n'importe quel plan.
     * - Le membre lui-même peut se désassigner de son propre plan.
     */
    @Transactional
    public void removeAssignment(Long memberId, Long actorMemberId,
                                 Long actorCoachId, boolean isAdmin) {
        MemberWorkoutAssignment assignment = assignmentRepository.findByMemberId(memberId)
                .orElseThrow(() -> new RuntimeException("Aucun plan actif pour ce membre"));

        if (isAdmin) {
            assignmentRepository.delete(assignment);
            return;
        }

        if (actorMemberId != null && actorMemberId.equals(memberId)) {
            assignmentRepository.delete(assignment);
            return;
        }

        if (actorCoachId != null) {
            boolean coachOwnsPlan =
                    assignment.getSource() == MemberWorkoutAssignment.AssignmentSource.COACH
                            && actorCoachId.equals(assignment.getAssignedByCoachId());
            if (!coachOwnsPlan) {
                throw new RuntimeException(
                        "Ce plan n'a pas été assigné par vous — retrait non autorisé");
            }
            assignmentRepository.delete(assignment);
            return;
        }

        throw new RuntimeException("Action non autorisée");
    }

    @Transactional
    public Map<String, Object> assignPlan(
            Long memberId,
            String planKeyInput,
            String notes,
            User actor,
            boolean asCoach) {

        if (asCoach && actor.getCoach() != null) {
            return assignStandardPlanByCoach(memberId, planKeyInput, notes, actor.getCoach());
        }

        Member member = memberService.getMemberById(memberId);
        String planKey = normalizePlanKey(planKeyInput);

        WorkoutPlanTemplate template = templateRepository.findByPlanKey(planKey)
                .orElseThrow(() -> new RuntimeException("Plan introuvable : " + planKeyInput));

        MemberWorkoutAssignment assignment = assignmentRepository.findByMemberId(memberId)
                .orElse(new MemberWorkoutAssignment());
        assignment.setMember(member);
        assignment.setPlanKey(template.getPlanKey());
        assignment.setPlanType(MemberWorkoutAssignment.PlanType.STANDARD);
        assignment.setCustomTemplateJson(null);
        assignment.setDisplayName(template.getDisplayName());

        if (actor.getRole() == Role.ADMIN) {
            assignment.setSource(MemberWorkoutAssignment.AssignmentSource.ADMIN);
            assignment.setAssignedByCoachId(null);
        } else {
            assignment.setSource(MemberWorkoutAssignment.AssignmentSource.SELF);
            assignment.setAssignedByCoachId(null);
        }

        if (notes != null && !notes.isBlank()) {
            assignment.setCoachNotes(notes.trim());
        }

        assignmentRepository.save(assignment);
        rejectAllPendingProposals(memberId);
        return assignmentToMap(assignment);
    }

    @Transactional
    public Map<String, Object> assignStandardPlanByCoach(
            Long memberId,
            String planKeyInput,
            String notes,
            Coach coach) {

        Member member = memberService.getMemberById(memberId);
        assertCoachRosterAccess(member.getId(), coach.getId());

        String planKey = normalizePlanKey(planKeyInput);
        WorkoutPlanTemplate template = templateRepository.findByPlanKey(planKey)
                .orElseThrow(() -> new RuntimeException("Plan introuvable : " + planKeyInput));

        MemberWorkoutAssignment assignment = assignmentRepository.findByMemberId(memberId)
                .orElse(new MemberWorkoutAssignment());
        assignment.setMember(member);
        assignment.setPlanKey(template.getPlanKey());
        assignment.setPlanType(MemberWorkoutAssignment.PlanType.STANDARD);
        assignment.setCustomTemplateJson(null);
        assignment.setDisplayName(template.getDisplayName());
        assignment.setSource(MemberWorkoutAssignment.AssignmentSource.COACH);
        assignment.setAssignedByCoachId(coach.getId());
        if (notes != null && !notes.isBlank()) {
            assignment.setCoachNotes(notes.trim());
        }

        assignmentRepository.save(assignment);
        rejectAllPendingProposals(memberId);
        return assignmentToMap(assignment);
    }

    @Transactional
    public Map<String, Object> assignCustomPlanByCoach(
            Long memberId,
            String displayName,
            Map<String, Object> schedule,
            String notes,
            Coach coach) {

        Member member = memberService.getMemberById(memberId);
        assertCoachRosterAccess(member.getId(), coach.getId());

        if (displayName == null || displayName.isBlank()) {
            throw new RuntimeException("Nom du plan personnalisé requis");
        }
        if (schedule == null || schedule.isEmpty()) {
            throw new RuntimeException("Planning requis");
        }

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("displayName", displayName.trim());
        payload.put("level", "Personnalisé");
        payload.put("days", schedule.size());
        payload.put("description", "Plan personnalisé par votre coach.");
        payload.put("schedule", schedule);

        String planKey = "CUSTOM_" + memberId + "_" + System.currentTimeMillis();
        String json;
        try {
            json = objectMapper.writeValueAsString(payload);
        } catch (Exception e) {
            throw new RuntimeException("JSON invalide : " + e.getMessage());
        }

        MemberWorkoutAssignment assignment = assignmentRepository.findByMemberId(memberId)
                .orElse(new MemberWorkoutAssignment());
        assignment.setMember(member);
        assignment.setPlanKey(planKey);
        assignment.setPlanType(MemberWorkoutAssignment.PlanType.CUSTOM);
        assignment.setCustomTemplateJson(json);
        assignment.setDisplayName(displayName.trim());
        assignment.setSource(MemberWorkoutAssignment.AssignmentSource.COACH);
        assignment.setAssignedByCoachId(coach.getId());
        if (notes != null && !notes.isBlank()) {
            assignment.setCoachNotes(notes.trim());
        }

        assignmentRepository.save(assignment);
        rejectAllPendingProposals(memberId);
        return assignmentToMap(assignment);
    }

    @Transactional
    public Map<String, Object> proposeStandardPlan(
            Long memberId,
            String planKeyInput,
            String notes,
            Coach coach) {

        Member member = memberService.getMemberById(memberId);
        assertCoachRosterAccess(member.getId(), coach.getId());

        String planKey = normalizePlanKey(planKeyInput);
        WorkoutPlanTemplate template = templateRepository.findByPlanKey(planKey)
                .orElseThrow(() -> new RuntimeException("Plan introuvable : " + planKeyInput));

        cancelPendingProposals(memberId);

        MemberWorkoutProposal proposal = new MemberWorkoutProposal();
        proposal.setMember(member);
        proposal.setPlanKey(template.getPlanKey());
        proposal.setDisplayName(template.getDisplayName());
        proposal.setPlanType(MemberWorkoutProposal.PlanType.STANDARD);
        proposal.setStatus(MemberWorkoutProposal.ProposalStatus.PENDING);
        proposal.setProposedByCoachId(coach.getId());
        if (notes != null && !notes.isBlank()) {
            proposal.setCoachNotes(notes.trim());
        }

        proposalRepository.save(proposal);
        return proposalToMap(proposal);
    }

    @Transactional
    public Map<String, Object> proposeCustomPlan(
            Long memberId,
            String displayName,
            Map<String, Object> schedule,
            String notes,
            Coach coach) {

        Member member = memberService.getMemberById(memberId);
        assertCoachRosterAccess(member.getId(), coach.getId());

        if (displayName == null || displayName.isBlank()) {
            throw new RuntimeException("Nom du plan personnalisé requis");
        }
        if (schedule == null || schedule.isEmpty()) {
            throw new RuntimeException("Planning requis");
        }

        cancelPendingProposals(memberId);

        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("displayName", displayName.trim());
        payload.put("level", "Personnalisé");
        payload.put("days", schedule.size());
        payload.put("description", "Plan personnalisé par votre coach.");
        payload.put("schedule", schedule);

        String planKey = "CUSTOM_" + memberId + "_" + System.currentTimeMillis();
        String json;
        try {
            json = objectMapper.writeValueAsString(payload);
        } catch (Exception e) {
            throw new RuntimeException("JSON invalide : " + e.getMessage());
        }

        MemberWorkoutProposal proposal = new MemberWorkoutProposal();
        proposal.setMember(member);
        proposal.setPlanKey(planKey);
        proposal.setDisplayName(displayName.trim());
        proposal.setCustomTemplateJson(json);
        proposal.setPlanType(MemberWorkoutProposal.PlanType.CUSTOM);
        proposal.setStatus(MemberWorkoutProposal.ProposalStatus.PENDING);
        proposal.setProposedByCoachId(coach.getId());
        if (notes != null && !notes.isBlank()) {
            proposal.setCoachNotes(notes.trim());
        }

        proposalRepository.save(proposal);
        return proposalToMap(proposal);
    }

    @Transactional
    public Map<String, Object> respondToProposal(Long memberId, Long proposalId, boolean accept) {
        MemberWorkoutProposal proposal = proposalRepository.findByIdAndMemberId(proposalId, memberId)
                .orElseThrow(() -> new RuntimeException("Proposition introuvable"));

        if (proposal.getStatus() != MemberWorkoutProposal.ProposalStatus.PENDING) {
            throw new RuntimeException("Cette proposition n'est plus en attente");
        }

        proposal.setRespondedAt(java.time.LocalDateTime.now());

        if (!accept) {
            proposal.setStatus(MemberWorkoutProposal.ProposalStatus.REJECTED);
            proposalRepository.save(proposal);
            return Map.of("accepted", false, "proposal", proposalToMap(proposal));
        }

        Member member = proposal.getMember();
        MemberWorkoutAssignment assignment = assignmentRepository.findByMemberId(memberId)
                .orElse(new MemberWorkoutAssignment());
        assignment.setMember(member);
        assignment.setPlanKey(proposal.getPlanKey());
        assignment.setSource(MemberWorkoutAssignment.AssignmentSource.COACH);
        assignment.setAssignedByCoachId(proposal.getProposedByCoachId());
        assignment.setCoachNotes(proposal.getCoachNotes());

        if (proposal.getPlanType() == MemberWorkoutProposal.PlanType.CUSTOM) {
            assignment.setPlanType(MemberWorkoutAssignment.PlanType.CUSTOM);
            assignment.setCustomTemplateJson(proposal.getCustomTemplateJson());
            assignment.setDisplayName(proposal.getDisplayName());
        } else {
            assignment.setPlanType(MemberWorkoutAssignment.PlanType.STANDARD);
            assignment.setCustomTemplateJson(null);
            templateRepository.findByPlanKey(proposal.getPlanKey())
                    .ifPresent(t -> assignment.setDisplayName(t.getDisplayName()));
        }

        assignmentRepository.save(assignment);
        proposal.setStatus(MemberWorkoutProposal.ProposalStatus.ACCEPTED);
        proposalRepository.save(proposal);
        rejectOtherPendingProposals(memberId, proposalId);

        return Map.of(
                "accepted", true,
                "assignment", assignmentToMap(assignment),
                "proposal", proposalToMap(proposal)
        );
    }

    private void cancelPendingProposals(Long memberId) {
        for (MemberWorkoutProposal p : proposalRepository.findByMemberIdAndStatusOrderByCreatedAtDesc(
                memberId, MemberWorkoutProposal.ProposalStatus.PENDING)) {
            p.setStatus(MemberWorkoutProposal.ProposalStatus.REJECTED);
            p.setRespondedAt(java.time.LocalDateTime.now());
            proposalRepository.save(p);
        }
    }

    private void rejectAllPendingProposals(Long memberId) {
        cancelPendingProposals(memberId);
    }

    private void rejectOtherPendingProposals(Long memberId, Long exceptId) {
        for (MemberWorkoutProposal p : proposalRepository.findByMemberIdAndStatusOrderByCreatedAtDesc(
                memberId, MemberWorkoutProposal.ProposalStatus.PENDING)) {
            if (!p.getId().equals(exceptId)) {
                p.setStatus(MemberWorkoutProposal.ProposalStatus.REJECTED);
                p.setRespondedAt(java.time.LocalDateTime.now());
                proposalRepository.save(p);
            }
        }
    }

    private void assertCoachRosterAccess(Long memberId, Long coachId) {
        if (!coachAssignmentRepository.existsByMemberIdAndCoachId(memberId, coachId)) {
            throw new RuntimeException("Ce membre n'est pas sous votre responsabilité");
        }
    }

    @Transactional
    public void assignCoachToMember(Long memberId, Long coachId) {
        Member member = memberService.getMemberById(memberId);
        Coach coach = coachRepository.findById(coachId)
                .orElseThrow(() -> new RuntimeException("Coach introuvable"));

        MemberCoachAssignment link = coachAssignmentRepository.findByMemberId(memberId)
                .orElse(new MemberCoachAssignment());
        link.setMember(member);
        link.setCoach(coach);
        coachAssignmentRepository.save(link);
    }

    public List<Member> getMembersForCoach(Long coachId) {
        return coachAssignmentRepository.findByCoachId(coachId).stream()
                .map(MemberCoachAssignment::getMember)
                .toList();
    }

    public Map<String, Object> getTodayForMember(Long memberId) {
        Map<String, Object> assignment = getMemberAssignment(memberId);
        if (assignment == null) return Map.of("hasAssignment", false);

        Map<String, Object> templateMap;
        String planName;
        if ("CUSTOM".equals(assignment.get("planType"))) {
            templateMap = parseCustomTemplateMap(assignment);
            planName = String.valueOf(assignment.getOrDefault("displayName", "Plan personnalisé"));
        } else {
            String planKey = (String) assignment.get("planKey");
            WorkoutPlanTemplate template = templateRepository.findByPlanKey(planKey)
                    .orElseThrow(() -> new RuntimeException("Template manquant"));
            templateMap = templateToMap(template);
            planName = template.getDisplayName();
        }

        String day = todayFrench();
        Map<String, Object> schedule = castSchedule(templateMap.get("schedule"));
        Map<String, Object> dayData = schedule != null
                ? (Map<String, Object>) schedule.get(day)
                : null;

        if (dayData == null) {
            return Map.of(
                    "hasAssignment", true,
                    "assignment", assignment,
                    "dayLabel", day,
                    "isRestDay", true,
                    "sessionType", "REPOS",
                    "muscles", List.of()
            );
        }

        String type = String.valueOf(dayData.getOrDefault("type", ""));
        String musclesRaw = String.valueOf(dayData.getOrDefault("muscles", ""));
        boolean isRest = "REPOS".equalsIgnoreCase(type) || musclesRaw.isBlank();

        return Map.of(
                "hasAssignment", true,
                "assignment", assignment,
                "planName", planName,
                "dayLabel", day,
                "sessionType", type,
                "muscles", isRest ? List.of() : parseMuscles(musclesRaw),
                "isRestDay", isRest
        );
    }

    private Map<String, Object> parseCustomTemplateMap(Map<String, Object> assignment) {
        try {
            String json = (String) assignment.get("customTemplateJson");
            if (json == null || json.isBlank()) {
                throw new RuntimeException("Plan personnalisé invalide");
            }
            return objectMapper.readValue(json, new TypeReference<>() {});
        } catch (Exception e) {
            throw new RuntimeException("Plan personnalisé invalide : " + e.getMessage());
        }
    }

    private void ensureCoachRoster(Member member, Coach coach) {
        if (!coachAssignmentRepository.existsByMemberIdAndCoachId(member.getId(), coach.getId())) {
            MemberCoachAssignment link = new MemberCoachAssignment();
            link.setMember(member);
            link.setCoach(coach);
            coachAssignmentRepository.save(link);
        }
    }

    private Map<String, Object> assignmentToMap(MemberWorkoutAssignment a) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("memberId", a.getMember().getId());
        m.put("planKey", a.getPlanKey());
        m.put("planType", a.getPlanType().name());
        if (a.getDisplayName() != null) {
            m.put("displayName", a.getDisplayName());
        } else {
            templateRepository.findByPlanKey(a.getPlanKey()).ifPresent(t ->
                    m.put("displayName", t.getDisplayName()));
        }
        if (a.getCustomTemplateJson() != null) {
            m.put("customTemplateJson", a.getCustomTemplateJson());
        }
        m.put("source", a.getSource().name());
        m.put("assignedByCoachId", a.getAssignedByCoachId());
        m.put("coachNotes", a.getCoachNotes());
        m.put("updatedAt", a.getUpdatedAt());
        m.put("status", "ACTIVE");
        return m;
    }

    private Map<String, Object> proposalToMap(MemberWorkoutProposal p) {
        Map<String, Object> m = new LinkedHashMap<>();
        m.put("proposalId", p.getId());
        m.put("memberId", p.getMember().getId());
        m.put("planKey", p.getPlanKey());
        m.put("displayName", p.getDisplayName());
        m.put("planType", p.getPlanType().name());
        m.put("source", "COACH");
        m.put("status", p.getStatus().name());
        m.put("proposedByCoachId", p.getProposedByCoachId());
        m.put("coachNotes", p.getCoachNotes());
        m.put("createdAt", p.getCreatedAt());
        if (p.getCustomTemplateJson() != null) {
            m.put("customTemplateJson", p.getCustomTemplateJson());
        }
        return m;
    }

    private Map<String, Object> templateToMap(WorkoutPlanTemplate t) {
        try {
            Map<String, Object> parsed = objectMapper.readValue(
                    t.getTemplateJson(), new TypeReference<>() {});
            Map<String, Object> m = new LinkedHashMap<>(parsed);
            m.put("planKey", t.getPlanKey());
            m.put("name", t.getDisplayName());
            m.put("displayName", t.getDisplayName());
            return m;
        } catch (Exception e) {
            throw new RuntimeException("JSON plan invalide", e);
        }
    }

    private String normalizePlanKey(String input) {
        if (input == null || input.isBlank()) {
            throw new RuntimeException("planKey requis");
        }
        String trimmed = input.trim();
        Optional<WorkoutPlanTemplate> byKey = templateRepository.findByPlanKey(trimmed.toUpperCase());
        if (byKey.isPresent()) return byKey.get().getPlanKey();

        for (WorkoutPlanTemplate t : templateRepository.findAll()) {
            if (t.getDisplayName().equalsIgnoreCase(trimmed)) {
                return t.getPlanKey();
            }
        }
        throw new RuntimeException("Plan introuvable : " + input);
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> castSchedule(Object schedule) {
        if (schedule instanceof Map<?, ?> map) {
            return (Map<String, Object>) map;
        }
        return null;
    }

    public static String todayFrench() {
        return DAY_NAMES.get(LocalDate.now().getDayOfWeek().getValue() - 1);
    }

    public static List<String> parseMuscles(String raw) {
        List<String> out = new ArrayList<>();
        for (String part : raw.split("\\+")) {
            String p = part.trim();
            if (p.isEmpty()) continue;
            out.addAll(expandAlias(p));
        }
        return out.stream().distinct().toList();
    }

    private static List<String> expandAlias(String part) {
        String lower = part.toLowerCase();
        if (lower.contains("bras")) return List.of("Biceps", "Triceps");
        if (lower.equals("ischio")) return List.of("Ischio-jambiers");
        if (lower.contains("tout le corps") || lower.contains("full")) {
            return List.of("Pectoraux", "Dorsaux", "Quadriceps");
        }
        return List.of(part);
    }

    // ── JSON seeds (catalogue unique) ──

    private String buildPplJson() {
        return """
        {"level":"Intermédiaire","days":6,"description":"Sépare poussée, tirage et jambes.","benefits":"2x/semaine par groupe musculaire.","schedule":{"Lundi":{"type":"PUSH","muscles":"Pectoraux + Épaules + Triceps"},"Mardi":{"type":"PULL","muscles":"Dorsaux + Biceps"},"Mercredi":{"type":"REPOS","muscles":""},"Jeudi":{"type":"LEGS","muscles":"Quadriceps + Ischio-jambiers + Fessiers"},"Vendredi":{"type":"PUSH","muscles":"Pectoraux + Épaules + Triceps"},"Samedi":{"type":"PULL","muscles":"Dorsaux + Biceps"},"Dimanche":{"type":"REPOS","muscles":""}}}
        """;
    }

    private String buildUpperLowerJson() {
        return """
        {"level":"Débutant","days":4,"description":"Haut / bas du corps en alternance.","benefits":"Récupération simple pour débuter.","schedule":{"Lundi":{"type":"UPPER","muscles":"Pectoraux + Dorsaux + Épaules + Biceps + Triceps"},"Mardi":{"type":"LOWER","muscles":"Quadriceps + Ischio-jambiers + Fessiers + Mollets"},"Mercredi":{"type":"REPOS","muscles":""},"Jeudi":{"type":"UPPER","muscles":"Pectoraux + Dorsaux + Épaules + Biceps + Triceps"},"Vendredi":{"type":"LOWER","muscles":"Quadriceps + Ischio-jambiers + Fessiers + Mollets"},"Samedi":{"type":"REPOS","muscles":""},"Dimanche":{"type":"REPOS","muscles":""}}}
        """;
    }

    private String buildFullBodyJson() {
        return """
        {"level":"Débutant","days":3,"description":"Corps entier à chaque séance.","benefits":"Efficace avec peu de jours disponibles.","schedule":{"Lundi":{"type":"FULL BODY","muscles":"Pectoraux + Dorsaux + Quadriceps"},"Mardi":{"type":"REPOS","muscles":""},"Mercredi":{"type":"FULL BODY","muscles":"Pectoraux + Dorsaux + Quadriceps"},"Jeudi":{"type":"REPOS","muscles":""},"Vendredi":{"type":"FULL BODY","muscles":"Pectoraux + Dorsaux + Quadriceps"},"Samedi":{"type":"REPOS","muscles":""},"Dimanche":{"type":"REPOS","muscles":""}}}
        """;
    }

    private String buildFourDayJson() {
        return """
        {"level":"Avancé","days":4,"description":"Split spécialisé 4 jours.","benefits":"Volume élevé par muscle.","schedule":{"Lundi":{"type":"POITRINE","muscles":"Pectoraux + Triceps"},"Mardi":{"type":"DOS","muscles":"Dorsaux + Biceps"},"Mercredi":{"type":"REPOS","muscles":""},"Jeudi":{"type":"JAMBES","muscles":"Quadriceps + Ischio-jambiers + Fessiers + Mollets"},"Vendredi":{"type":"ÉPAULES","muscles":"Épaules + Trapèzes"},"Samedi":{"type":"REPOS","muscles":""},"Dimanche":{"type":"REPOS","muscles":""}}}
        """;
    }
}
