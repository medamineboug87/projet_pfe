package com.example.project_backend.Controller;

import com.example.project_backend.Entity.Member;
import com.example.project_backend.Entity.User;
import com.example.project_backend.Repository.UserRepository;
import com.example.project_backend.Service.MemberService;
import com.example.project_backend.Service.WorkoutPlanService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/members")
@CrossOrigin(origins = "*")
public class MemberController {

    private final MemberService memberService;
    private final UserRepository userRepository;
    private final WorkoutPlanService workoutPlanService;

    public MemberController(MemberService memberService,
                            UserRepository userRepository,
                            WorkoutPlanService workoutPlanService) {
        this.memberService  = memberService;
        this.userRepository = userRepository;
        this.workoutPlanService = workoutPlanService;
    }

    // ── GET ALL ──
    @GetMapping
    public ResponseEntity<List<Member>> getAllMembers() {
        return ResponseEntity.ok(memberService.getAllMembers());
    }

    // ── GET BY ID ──
    @GetMapping("/{id}")
    public ResponseEntity<?> getMemberById(@PathVariable Long id) {
        try {
            return ResponseEntity.ok(memberService.getMemberById(id));
        } catch (RuntimeException e) {
            return ResponseEntity.notFound().build();
        }
    }

    // ── CREATE ──
    @PostMapping
    public ResponseEntity<?> createMember(@RequestBody Member member) {
        if (member.getFullName() == null || member.getFullName().isBlank()) {
            return ResponseEntity.badRequest()
                    .body(Map.of("error", "fullName est obligatoire"));
        }
        if (member.getAge() <= 0 || member.getAge() > 120) {
            return ResponseEntity.badRequest()
                    .body(Map.of("error", "Age invalide"));
        }
        if (member.getWeight() <= 0) {
            return ResponseEntity.badRequest()
                    .body(Map.of("error", "Poids invalide"));
        }
        if (member.getHeight() <= 0) {
            return ResponseEntity.badRequest()
                    .body(Map.of("error", "Taille invalide"));
        }
        return ResponseEntity.ok(memberService.createMember(member));
    }

    // ── UPDATE ──
    @PutMapping("/{id}")
    public ResponseEntity<?> updateMember(@PathVariable Long id,
                                          @RequestBody Member updatedMember) {
        try {
            return ResponseEntity.ok(memberService.updateMember(id, updatedMember));
        } catch (RuntimeException e) {
            return ResponseEntity.notFound().build();
        }
    }

    // ── PROFIL ──
    @GetMapping("/{id}/profile")
    public ResponseEntity<Map<String, Object>> getMemberProfile(
            @PathVariable Long id) {
        try {
            Member member = memberService.getMemberById(id);
            Map<String, Object> profile = buildProfile(member);
            return ResponseEntity.ok(profile);
        } catch (RuntimeException e) {
            return ResponseEntity.notFound().build();
        }
    }

    // ── UPDATE PROFIL ──
    // CORRECTION #2 : synchronisation User.email et User.phone après mise à jour du membre
    @PutMapping("/{id}/profile")
    public ResponseEntity<?> updateProfile(@PathVariable Long id,
                                           @RequestBody Member updatedMember) {
        try {
            Member member = memberService.getMemberById(id);

            member.setFullName(updatedMember.getFullName());
            member.setAge(updatedMember.getAge());
            member.setWeight(updatedMember.getWeight());
            member.setHeight(updatedMember.getHeight());

            // Préserver le genre si non fourni
            if (updatedMember.getGender() != null && !updatedMember.getGender().isBlank()) {
                member.setGender(updatedMember.getGender());
            }

            // Mettre à jour email et phone dans Member
            if (updatedMember.getEmail() != null) {
                member.setEmail(updatedMember.getEmail());
            }
            if (updatedMember.getPhone() != null) {
                member.setPhone(updatedMember.getPhone());
            }

            Member saved = memberService.updateMember(id, member);

            // CORRECTION #2 : mettre à jour aussi User.email et User.phone
            // pour que le login par email/téléphone reste cohérent après modification du profil
            userRepository.findByMemberId(id).ifPresent(user -> {
                boolean changed = false;

                if (updatedMember.getEmail() != null
                        && !updatedMember.getEmail().isBlank()
                        && !updatedMember.getEmail().equals(user.getEmail())) {

                    // Vérifier que le nouvel email n'est pas déjà pris par un autre utilisateur
                    boolean emailTaken = userRepository.existsByEmail(updatedMember.getEmail())
                            && !updatedMember.getEmail().equals(user.getEmail());

                    if (!emailTaken) {
                        user.setEmail(updatedMember.getEmail());
                        changed = true;
                    }
                }

                if (updatedMember.getPhone() != null
                        && !updatedMember.getPhone().isBlank()
                        && !updatedMember.getPhone().equals(user.getPhone())) {

                    // Vérifier que le nouveau téléphone n'est pas déjà pris
                    boolean phoneTaken = userRepository.existsByPhone(updatedMember.getPhone())
                            && !updatedMember.getPhone().equals(user.getPhone());

                    if (!phoneTaken) {
                        user.setPhone(updatedMember.getPhone());
                        changed = true;
                    }
                }

                if (changed) {
                    userRepository.save(user);
                }
            });

            return ResponseEntity.ok(saved);

        } catch (RuntimeException e) {
            return ResponseEntity.notFound().build();
        }
    }

    // ── DELETE ──
    @DeleteMapping("/{id}")
    public ResponseEntity<?> deleteMember(@PathVariable Long id) {
        try {
            memberService.deleteMember(id);
            return ResponseEntity.ok(Map.of("message", "Membre supprimé"));
        } catch (RuntimeException e) {
            return ResponseEntity.notFound().build();
        }
    }

    // ── Helper : construction du profil + BMI ──
    private Map<String, Object> buildProfile(Member member) {
        Map<String, Object> profile = new HashMap<>();
        profile.put("id",               member.getId());
        profile.put("fullName",         member.getFullName());
        profile.put("age",              member.getAge());
        profile.put("gender",           member.getGender());
        profile.put("weight",           member.getWeight());
        profile.put("height",           member.getHeight());
        profile.put("registrationDate", member.getRegistrationDate());
        profile.put("email",            member.getEmail());
        profile.put("phone",            member.getPhone());

        if (member.getHeight() > 0) {
            double bmi = member.getWeight()
                    / Math.pow(member.getHeight() / 100.0, 2);
            double bmiRounded = Math.round(bmi * 10.0) / 10.0;
            profile.put("bmi", bmiRounded);

            String category;
            if      (bmi < 18.5) category = "Insuffisance pondérale";
            else if (bmi < 25.0) category = "Poids normal";
            else if (bmi < 30.0) category = "Surpoids";
            else                 category = "Obésité";

            profile.put("bmiCategory", category);
        }
        return profile;
    }

    @GetMapping("/coach/{coachId}")
    public ResponseEntity<?> getMembersByCoach(@PathVariable Long coachId) {
        try {
            List<Map<String, Object>> result = workoutPlanService.getMembersForCoach(coachId).stream()
                    .map(this::memberToSummaryMap)
                    .toList();
            return ResponseEntity.ok(result);
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    private Map<String, Object> memberToSummaryMap(Member member) {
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