package com.example.project_backend.Config;

import jakarta.annotation.PostConstruct;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/**
 * Ajoute les colonnes workout-plan manquantes sur les bases déjà créées
 * (Hibernate ddl-auto=update ne les ajoute pas toujours).
 */
@Component
public class WorkoutPlanSchemaMigration {

    private static final Logger log = LoggerFactory.getLogger(WorkoutPlanSchemaMigration.class);

    private final JdbcTemplate jdbcTemplate;

    public WorkoutPlanSchemaMigration(JdbcTemplate jdbcTemplate) {
        this.jdbcTemplate = jdbcTemplate;
    }

    @PostConstruct
    public void migrate() {
        patchAssignments();
        patchProposals();
    }

    private void patchAssignments() {
        addColumnIfMissing(
                "member_workout_assignments",
                "plan_type",
                "VARCHAR(16) NOT NULL DEFAULT 'STANDARD'"
        );
        addColumnIfMissing(
                "member_workout_assignments",
                "custom_template_json",
                "TEXT"
        );
        addColumnIfMissing(
                "member_workout_assignments",
                "display_name",
                "VARCHAR(120)"
        );
        jdbcTemplate.execute(
                "UPDATE member_workout_assignments SET plan_type = 'STANDARD' WHERE plan_type IS NULL"
        );
    }

    private void patchProposals() {
        addColumnIfMissing(
                "member_workout_proposals",
                "plan_type",
                "VARCHAR(16) NOT NULL DEFAULT 'STANDARD'"
        );
        addColumnIfMissing(
                "member_workout_proposals",
                "custom_template_json",
                "TEXT"
        );
        addColumnIfMissing(
                "member_workout_proposals",
                "display_name",
                "VARCHAR(120)"
        );
        jdbcTemplate.execute(
                "UPDATE member_workout_proposals SET plan_type = 'STANDARD' WHERE plan_type IS NULL"
        );
    }

    private void addColumnIfMissing(String table, String column, String definition) {
        if (columnExists(table, column)) {
            return;
        }
        try {
            jdbcTemplate.execute(
                    "ALTER TABLE " + table + " ADD COLUMN " + column + " " + definition
            );
            log.info("Colonne ajoutée : {}.{}", table, column);
        } catch (Exception e) {
            log.warn("Migration {}.{} : {}", table, column, e.getMessage());
        }
    }

    private boolean columnExists(String table, String column) {
        Integer count = jdbcTemplate.queryForObject(
                """
                SELECT COUNT(*) FROM information_schema.columns
                WHERE table_schema = 'public'
                  AND table_name = ?
                  AND column_name = ?
                """,
                Integer.class,
                table,
                column
        );
        return count != null && count > 0;
    }
}
