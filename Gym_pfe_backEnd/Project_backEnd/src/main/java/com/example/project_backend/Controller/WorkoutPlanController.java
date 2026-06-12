package com.example.project_backend.Controller;

import com.example.project_backend.Entity.Member;
import com.example.project_backend.Entity.Role;
import com.example.project_backend.Entity.User;
import com.example.project_backend.Repository.UserRepository;
import com.example.project_backend.Service.WorkoutPlanService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/workout-plans")
@CrossOrigin(origins = "*")
public class WorkoutPlanController {

    private final WorkoutPlanService workoutPlanService;
    private final UserRepository userRepository;

    public WorkoutPlanController(WorkoutPlanService workoutPlanService,
                                 UserRepository userRepository) {
        this.workoutPlanService = workoutPlanService;
        this.userRepository = userRepository;
    }

    @GetMapping("/templates")
    public ResponseEntity<List<Map<String, Object>>> listTemplates() {
        return ResponseEntity.ok(workoutPlanService.listActiveTemplates());
    }

    @GetMapping("/members/{memberId}/assignment")
    public ResponseEntity<?> getAssignment(@PathVariable Long memberId) {
        try {
            User actor = currentUser();
            assertCanAccessMember(actor, memberId);
            Map<String, Object> assignment = workoutPlanService.getMemberAssignment(memberId);
            if (assignment == null) {
                return ResponseEntity.ok(Map.of("hasAssignment", false));
            }
            return ResponseEntity.ok(Map.of(
                    "hasAssignment", true,
                    "assignment", assignment
            ));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/members/{memberId}/today")
    public ResponseEntity<?> getToday(@PathVariable Long memberId) {
        try {
            assertCanAccessMember(currentUser(), memberId);
            return ResponseEntity.ok(workoutPlanService.getTodayForMember(memberId));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PutMapping("/members/{memberId}/assignment")
    public ResponseEntity<?> assignPlan(
            @PathVariable Long memberId,
            @RequestBody Map<String, Object> body) {

        try {
            User actor = currentUser();
            String planKey = body.get("planKey") != null
                    ? body.get("planKey").toString()
                    : (body.get("planName") != null ? body.get("planName").toString() : null);
            String notes = body.get("coachNotes") != null ? body.get("coachNotes").toString() : null;
            boolean isCustom = Boolean.TRUE.equals(body.get("custom"))
                    || body.get("schedule") != null;

            boolean asCoach = actor.getRole() == Role.COACH;
            boolean asAdmin = actor.getRole() == Role.ADMIN;
            boolean asMember = actor.getRole() == Role.MEMBER;

            if (asMember) {
                if (actor.getMember() == null || !actor.getMember().getId().equals(memberId)) {
                    return ResponseEntity.status(403).body(Map.of("error", "Accès refusé"));
                }
            } else if (asCoach) {
                if (actor.getCoach() == null) {
                    return ResponseEntity.status(403).body(Map.of("error", "Profil coach manquant"));
                }
            } else if (!asAdmin) {
                return ResponseEntity.status(403).body(Map.of("error", "Rôle non autorisé"));
            }

            if (asCoach) {
                Map<String, Object> saved;
                if (isCustom) {
                    String displayName = body.get("displayName") != null
                            ? body.get("displayName").toString()
                            : "Plan personnalisé";
                    @SuppressWarnings("unchecked")
                    Map<String, Object> schedule = body.get("schedule") instanceof Map
                            ? (Map<String, Object>) body.get("schedule")
                            : Map.of();
                    saved = workoutPlanService.assignCustomPlanByCoach(
                            memberId, displayName, schedule, notes, actor.getCoach());
                } else {
                    saved = workoutPlanService.assignPlan(
                            memberId, planKey, notes, actor, true);
                }
                return ResponseEntity.ok(Map.of(
                        "message", "Plan assigné au membre",
                        "assignment", saved
                ));
            }

            Map<String, Object> saved = workoutPlanService.assignPlan(
                    memberId, planKey, notes, actor, false);

            return ResponseEntity.ok(Map.of(
                    "message", "Plan assigné",
                    "assignment", saved
            ));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/members/{memberId}/proposals")
    public ResponseEntity<?> listProposals(@PathVariable Long memberId) {
        try {
            assertCanAccessMember(currentUser(), memberId);
            return ResponseEntity.ok(Map.of(
                    "proposals", workoutPlanService.listPendingProposals(memberId)
            ));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PostMapping("/members/{memberId}/proposals")
    public ResponseEntity<?> createProposal(
            @PathVariable Long memberId,
            @RequestBody Map<String, Object> body) {

        try {
            User actor = currentUser();
            if (actor.getRole() != Role.COACH || actor.getCoach() == null) {
                return ResponseEntity.status(403).body(Map.of("error", "Réservé aux coaches"));
            }

            String notes = body.get("coachNotes") != null ? body.get("coachNotes").toString() : null;
            boolean isCustom = Boolean.TRUE.equals(body.get("custom"))
                    || body.get("schedule") != null;

            Map<String, Object> result;
            if (isCustom) {
                String displayName = body.get("displayName") != null
                        ? body.get("displayName").toString()
                        : "Plan personnalisé";
                @SuppressWarnings("unchecked")
                Map<String, Object> schedule = body.get("schedule") instanceof Map
                        ? (Map<String, Object>) body.get("schedule")
                        : Map.of();
                result = workoutPlanService.proposeCustomPlan(
                        memberId, displayName, schedule, notes, actor.getCoach());
            } else {
                String planKey = body.get("planKey") != null
                        ? body.get("planKey").toString()
                        : (body.get("planName") != null ? body.get("planName").toString() : null);
                result = workoutPlanService.proposeStandardPlan(
                        memberId, planKey, notes, actor.getCoach());
            }

            return ResponseEntity.ok(Map.of(
                    "message", "Proposition envoyée au membre",
                    "proposal", result
            ));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PostMapping("/members/{memberId}/proposals/{proposalId}/respond")
    public ResponseEntity<?> respondToProposal(
            @PathVariable Long memberId,
            @PathVariable Long proposalId,
            @RequestBody Map<String, Object> body) {

        try {
            User actor = currentUser();
            if (actor.getRole() != Role.MEMBER
                    || actor.getMember() == null
                    || !actor.getMember().getId().equals(memberId)) {
                return ResponseEntity.status(403).body(Map.of("error", "Accès refusé"));
            }
            boolean accept = Boolean.TRUE.equals(body.get("accept"));
            return ResponseEntity.ok(workoutPlanService.respondToProposal(memberId, proposalId, accept));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    /**
     * Retrait du plan actif chez le membre.
     * - COACH : ne peut retirer que ses propres propositions acceptées.
     * - ADMIN : peut retirer n'importe quel plan.
     * - MEMBER : peut se désassigner de son propre plan.
     */
    @DeleteMapping("/members/{memberId}/assignment")
    public ResponseEntity<?> removeAssignment(@PathVariable Long memberId) {
        try {
            User actor = currentUser();

            boolean isAdmin = actor.getRole() == Role.ADMIN;
            Long actorMemberId = actor.getMember() != null ? actor.getMember().getId() : null;
            Long actorCoachId = actor.getCoach() != null ? actor.getCoach().getId() : null;

            if (!isAdmin && actorMemberId == null && actorCoachId == null) {
                return ResponseEntity.status(403).body(Map.of("error", "Rôle non autorisé"));
            }

            workoutPlanService.removeAssignment(
                    memberId, actorMemberId, actorCoachId, isAdmin);

            return ResponseEntity.ok(Map.of("message", "Plan retiré du membre"));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PutMapping("/members/{memberId}/coach")
    public ResponseEntity<?> assignCoach(
            @PathVariable Long memberId,
            @RequestBody Map<String, Object> body) {

        try {
            User actor = currentUser();
            if (actor.getRole() != Role.ADMIN && actor.getRole() != Role.COACH) {
                return ResponseEntity.status(403).body(Map.of("error", "Rôle non autorisé"));
            }
            Long coachId = Long.parseLong(body.get("coachId").toString());
            workoutPlanService.assignCoachToMember(memberId, coachId);
            return ResponseEntity.ok(Map.of("message", "Coach assigné au membre"));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    private User currentUser() {
        String username = SecurityContextHolder.getContext().getAuthentication().getName();
        return userRepository.findByUsername(username)
                .orElseThrow(() -> new RuntimeException("Utilisateur introuvable"));
    }

    private void assertCanAccessMember(User actor, Long memberId) {
        if (actor.getRole() == Role.ADMIN) return;
        if (actor.getRole() == Role.MEMBER) {
            if (actor.getMember() != null && actor.getMember().getId().equals(memberId)) return;
            throw new RuntimeException("Accès refusé");
        }
        if (actor.getRole() == Role.COACH) {
            // Coach peut lire tous les membres (dashboard actuel) — filtrage optionnel via roster
            return;
        }
        throw new RuntimeException("Accès refusé");
    }
}
