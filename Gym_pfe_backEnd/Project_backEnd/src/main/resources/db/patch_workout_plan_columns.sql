-- Exécuter une fois si l'erreur « plan_type n'existe pas » persiste après redémarrage du backend.

ALTER TABLE member_workout_assignments
    ADD COLUMN IF NOT EXISTS plan_type VARCHAR(16) NOT NULL DEFAULT 'STANDARD';

ALTER TABLE member_workout_assignments
    ADD COLUMN IF NOT EXISTS custom_template_json TEXT;

ALTER TABLE member_workout_assignments
    ADD COLUMN IF NOT EXISTS display_name VARCHAR(120);

ALTER TABLE member_workout_proposals
    ADD COLUMN IF NOT EXISTS plan_type VARCHAR(16) NOT NULL DEFAULT 'STANDARD';

ALTER TABLE member_workout_proposals
    ADD COLUMN IF NOT EXISTS custom_template_json TEXT;

ALTER TABLE member_workout_proposals
    ADD COLUMN IF NOT EXISTS display_name VARCHAR(120);

UPDATE member_workout_assignments SET plan_type = 'STANDARD' WHERE plan_type IS NULL;
UPDATE member_workout_proposals SET plan_type = 'STANDARD' WHERE plan_type IS NULL;
