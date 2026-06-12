package com.example.project_backend.Controller;

import com.example.project_backend.Entity.Coach;
import com.example.project_backend.Entity.Member;
import com.example.project_backend.Repository.CoachRepository;
import com.example.project_backend.Repository.UserRepository;
import com.example.project_backend.Service.WorkoutPlanService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/coaches")
@CrossOrigin(origins = "*")
public class CoachController {

    private final CoachRepository coachRepository;
    private final UserRepository  userRepository;
    private final WorkoutPlanService workoutPlanService;

    public CoachController(CoachRepository coachRepository,
                           UserRepository userRepository,
                           WorkoutPlanService workoutPlanService) {
        this.coachRepository = coachRepository;
        this.userRepository  = userRepository;
        this.workoutPlanService = workoutPlanService;
    }

    // ── Profil du coach ──
    @GetMapping("/profile/{coachId}")
    public ResponseEntity<?> getCoachProfile(@PathVariable Long coachId) {
        Coach coach = coachRepository.findById(coachId).orElse(null);
        if (coach == null) return ResponseEntity.notFound().build();

        Map<String, Object> profile = new HashMap<>();
        profile.put("id",         coach.getId());
        profile.put("fullName",   coach.getFullName());
        profile.put("email",      coach.getEmail());
        profile.put("phone",      coach.getPhone());
        profile.put("experience", coach.getExperience());
        profile.put("active",     coach.isActive());

        if (coach.getUser() != null) {
            profile.put("username", coach.getUser().getUsername());
        }

        return ResponseEntity.ok(profile);
    }

    // ── Modifier le profil ──
    // FIX AVERTISSEMENT 4 : le champ "experience" est maintenant mis à jour
    @PutMapping("/profile/{coachId}")
    public ResponseEntity<?> updateCoachProfile(
            @PathVariable Long coachId,
            @RequestBody Map<String, String> request) {

        Coach coach = coachRepository.findById(coachId).orElse(null);
        if (coach == null) return ResponseEntity.notFound().build();

        if (request.containsKey("fullName") && request.get("fullName") != null) {
            coach.setFullName(request.get("fullName").trim());
        }
        if (request.containsKey("email") && request.get("email") != null) {
            coach.setEmail(request.get("email").trim());
        }
        if (request.containsKey("phone") && request.get("phone") != null) {
            coach.setPhone(request.get("phone").trim());
        }
        // FIX : champ experience ignoré avant cette correction
        if (request.containsKey("experience") && request.get("experience") != null) {
            try {
                int exp = Integer.parseInt(request.get("experience").trim());
                if (exp >= 0) {
                    coach.setExperience(exp);
                }
            } catch (NumberFormatException e) {
                return ResponseEntity.badRequest()
                        .body(Map.of("error", "Le champ experience doit être un entier >= 0"));
            }
        }

        coachRepository.save(coach);
        return ResponseEntity.ok(Map.of("message", "Profil mis à jour avec succès"));
    }

    // ── Membres assignés à un coach ──
    @GetMapping("/{coachId}/members")
    public ResponseEntity<?> getCoachMembers(@PathVariable Long coachId) {
        if (!coachRepository.existsById(coachId)) {
            return ResponseEntity.notFound().build();
        }
        List<Map<String, Object>> result = workoutPlanService.getMembersForCoach(coachId).stream()
                .map(this::memberToMap)
                .toList();
        return ResponseEntity.ok(result);
    }

    private Map<String, Object> memberToMap(Member member) {
        Map<String, Object> map = new HashMap<>();
        map.put("id", member.getId());
        map.put("fullName", member.getFullName());
        map.put("age", member.getAge());
        map.put("gender", member.getGender());
        map.put("email", member.getEmail());
        map.put("phone", member.getPhone());
        map.put("weight", member.getWeight());
        map.put("height", member.getHeight());
        map.put("registrationDate", member.getRegistrationDate());
        userRepository.findByMemberId(member.getId()).ifPresent(user -> {
            map.put("userId", user.getId());
            map.put("username", user.getUsername());
        });
        return map;
    }
}