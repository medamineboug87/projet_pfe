package com.example.project_backend.Controller;

import com.example.project_backend.DTO.LoginRequest;
import com.example.project_backend.DTO.RegisterRequest;
import com.example.project_backend.Entity.Role;
import com.example.project_backend.Entity.Subscription;
import com.example.project_backend.Entity.User;
import com.example.project_backend.Repository.CoachRepository;
import com.example.project_backend.Repository.SubscriptionRepository;
import com.example.project_backend.Repository.UserRepository;
import com.example.project_backend.Security.JwtService;
import com.example.project_backend.Service.UserService;
import org.springframework.http.ResponseEntity;
import org.springframework.security.authentication.AuthenticationManager;
import org.springframework.security.authentication.BadCredentialsException;
import org.springframework.security.authentication.UsernamePasswordAuthenticationToken;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.web.bind.annotation.*;

import java.util.HashMap;
import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/auth")
@CrossOrigin(origins = "*")
public class AuthController {

    private final UserService userService;
    private final JwtService jwtService;
    private final AuthenticationManager authenticationManager;
    private final UserRepository userRepository;
    private final SubscriptionRepository subscriptionRepository;
    private final CoachRepository coachRepository;

    public AuthController(UserService userService,
                          JwtService jwtService,
                          AuthenticationManager authenticationManager,
                          UserRepository userRepository,
                          SubscriptionRepository subscriptionRepository,
                          CoachRepository coachRepository) {
        this.userService = userService;
        this.jwtService = jwtService;
        this.authenticationManager = authenticationManager;
        this.userRepository = userRepository;
        this.subscriptionRepository = subscriptionRepository;
        this.coachRepository = coachRepository;
    }

    // ── REGISTER SIMPLE ──
    @PostMapping("/register")
    public ResponseEntity<?> register(@RequestBody RegisterRequest request) {
        User user = new User();
        user.setUsername(request.getUsername());
        user.setPassword(request.getPassword());
        if (request.getRole() != null) {
            user.setRole(request.getRole());
        }
        userService.register(user, request.getMemberId());
        return ResponseEntity.ok(Map.of("message", "Utilisateur créé avec succès"));
    }

    // ── LOGIN ──
    @PostMapping("/login")
    public ResponseEntity<?> login(@RequestBody LoginRequest request) {
        try {
            String identifier = request.getIdentifier() != null
                    ? request.getIdentifier().trim() : "";
            if (identifier.isBlank()) {
                return ResponseEntity.status(401).body(Map.of(
                        "error", "IDENTIFIER_NOT_FOUND",
                        "message", "Email ou nom d'utilisateur requis."));
            }

            User user = userRepository.findByIdentifier(identifier)
                    .orElse(null);
            if (user == null) {
                return ResponseEntity.status(401).body(Map.of(
                        "error", "IDENTIFIER_NOT_FOUND",
                        "message", "Aucun compte avec cet email ou nom d'utilisateur."));
            }

            try {
                authenticationManager.authenticate(
                        new UsernamePasswordAuthenticationToken(
                                user.getUsername(),
                                request.getPassword()
                        )
                );
            } catch (BadCredentialsException e) {
                return ResponseEntity.status(401).body(Map.of(
                        "error", "WRONG_PASSWORD",
                        "message", "Mot de passe incorrect."));
            }

            // Bloquer les membres avec abonnement PENDING uniquement
            if (user.getRole() == Role.MEMBER && user.getMember() != null) {
                Long memberId = user.getMember().getId();
                List<Subscription> allSubs = subscriptionRepository.findByMemberId(memberId);

                boolean hasActive  = allSubs.stream().anyMatch(s -> "ACTIVE".equals(s.getStatus()));
                boolean hasPending = allSubs.stream().anyMatch(s -> "PENDING".equals(s.getStatus()));

                if (hasPending && !hasActive) {
                    return ResponseEntity.status(403).body(Map.of(
                            "error", "PENDING",
                            "message", "Votre compte n'est pas encore activé. Contactez l'administration de la salle."
                    ));
                }
                // Optionnel : bloquer si aucun abonnement du tout
                if (allSubs.isEmpty()) {
                    return ResponseEntity.status(403).body(Map.of(
                            "error", "NO_SUBSCRIPTION",
                            "message", "Aucun abonnement actif."
                    ));
                }
            }

            String token = jwtService.generateToken(user.getUsername(), user.getRole().name());

            Long memberId = user.getMember() != null ? user.getMember().getId() : null;
            Long coachId  = user.getCoach()  != null ? user.getCoach().getId()  : null;

            Map<String, Object> response = new HashMap<>();
            response.put("token",    token);
            response.put("role",     user.getRole().name());
            response.put("username", user.getUsername());
            response.put("memberId", memberId != null ? memberId : 0);
            response.put("coachId",  coachId  != null ? coachId  : 0);

            return ResponseEntity.ok(response);

        } catch (Exception e) {
            return ResponseEntity.status(401).body(Map.of(
                    "error", "LOGIN_FAILED",
                    "message", "Connexion impossible. Réessayez."));
        }
    }

    // ── GET COACH USERNAME ──
    @GetMapping("/coach-username")
    public ResponseEntity<?> getCoachUsername() {
        try {
            String currentUsername = SecurityContextHolder.getContext()
                    .getAuthentication().getName();

            User currentUser = userRepository.findByUsername(currentUsername)
                    .orElseThrow(() -> new RuntimeException("User not found"));

            User coachUser;

            if (currentUser.getRole() == Role.MEMBER) {
                coachUser = userRepository.findFirstByRole(Role.COACH)
                        .orElseThrow(() -> new RuntimeException("Aucun coach disponible"));
            } else {
                return ResponseEntity.badRequest().body(Map.of("error", "Réservé aux membres"));
            }

            return ResponseEntity.ok(Map.of("username", coachUser.getUsername()));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    // ── GET MEMBER USERNAME ──
    @GetMapping("/member-username/{memberId}")
    public ResponseEntity<?> getMemberUsername(@PathVariable Long memberId) {
        try {
            User user = userRepository.findByMemberId(memberId)
                    .orElseThrow(() -> new RuntimeException("User not found for memberId: " + memberId));
            return ResponseEntity.ok(Map.of("username", user.getUsername()));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    // ── Réinitialisation mot de passe par téléphone ──
    @PostMapping("/reset-password")
    public ResponseEntity<?> resetPassword(@RequestBody Map<String, String> request) {
        try {
            String phone = request.get("phone");
            String newPassword = request.get("newPassword");
            userService.resetPasswordByPhone(phone, newPassword);
            return ResponseEntity.ok(Map.of(
                    "message", "Mot de passe réinitialisé avec succès"));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/coach-username/{coachId}")
    public ResponseEntity<?> getCoachUsernameById(@PathVariable Long coachId) {
        try {
            return coachRepository.findById(coachId)
                    .map(coach -> {
                        if (coach.getUser() == null)
                            return ResponseEntity.badRequest()
                                    .body(Map.of("error", "Coach sans compte utilisateur"));
                        return ResponseEntity.ok(Map.of("username", coach.getUser().getUsername()));
                    })
                    .orElse(ResponseEntity.notFound().build());
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }
}