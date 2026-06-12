package com.example.project_backend.Repository;

import com.example.project_backend.Entity.WorkoutPlanTemplate;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;

public interface WorkoutPlanTemplateRepository extends JpaRepository<WorkoutPlanTemplate, Long> {
    Optional<WorkoutPlanTemplate> findByPlanKey(String planKey);
    boolean existsByPlanKey(String planKey);
    List<WorkoutPlanTemplate> findByActiveTrueOrderByDisplayNameAsc();
}
