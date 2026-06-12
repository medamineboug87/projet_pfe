package com.example.project_backend.Controller;

import com.example.project_backend.Service.WorkoutPlanService;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;

import java.util.List;
import java.util.Map;

@RestController
@RequestMapping("/admin/workout-plans")
@CrossOrigin(origins = "*")
public class AdminWorkoutPlanController {

    private final WorkoutPlanService workoutPlanService;

    public AdminWorkoutPlanController(WorkoutPlanService workoutPlanService) {
        this.workoutPlanService = workoutPlanService;
    }

    @GetMapping
    public ResponseEntity<List<Map<String, Object>>> listAll() {
        return ResponseEntity.ok(workoutPlanService.listAllTemplatesAdmin());
    }

    @PostMapping
    public ResponseEntity<?> create(@RequestBody Map<String, Object> body) {
        try {
            return ResponseEntity.ok(workoutPlanService.createTemplate(body));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PutMapping("/{id}")
    public ResponseEntity<?> update(@PathVariable Long id, @RequestBody Map<String, Object> body) {
        try {
            return ResponseEntity.ok(workoutPlanService.updateTemplate(id, body));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<?> deactivate(@PathVariable Long id) {
        try {
            workoutPlanService.deactivateTemplate(id);
            return ResponseEntity.ok(Map.of("message", "Plan désactivé"));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @PostMapping("/{id}/activate")
    public ResponseEntity<?> activate(@PathVariable Long id) {
        try {
            workoutPlanService.activateTemplate(id);
            return ResponseEntity.ok(Map.of("message", "Plan activé"));
        } catch (RuntimeException e) {
            return ResponseEntity.badRequest().body(Map.of("error", e.getMessage()));
        }
    }

    @GetMapping("/assignments")
    public ResponseEntity<List<Map<String, Object>>> listAssignments() {
        return ResponseEntity.ok(workoutPlanService.listAllAssignmentsAdmin());
    }
}
