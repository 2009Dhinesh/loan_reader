-- ===========================================================================
--  ClaimShield AI - MySQL 8 schema
-- ---------------------------------------------------------------------------
--  A futuristic AI motor-insurance claim automation platform.
--  This file creates the production database from scratch and mirrors the
--  SQLAlchemy models in backend/app/models exactly (11 tables).
--
--  Usage:
--      mysql -u root -p < database/schema.sql
--  or paste into MySQL Workbench / phpMyAdmin.
--
--  The Flask backend also runs `db.create_all()` on start-up, so the schema is
--  kept in sync automatically. This script is the authoritative MySQL DDL for
--  the academic report / production deployment.
-- ===========================================================================

CREATE DATABASE IF NOT EXISTS `claimshield`
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_unicode_ci;

USE `claimshield`;

SET NAMES utf8mb4;
SET FOREIGN_KEY_CHECKS = 0;

-- ---------------------------------------------------------------------------
-- 1. users
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `users`;
CREATE TABLE `users` (
  `id`                  INT           NOT NULL AUTO_INCREMENT,
  `full_name`           VARCHAR(120)  NOT NULL,
  `email`               VARCHAR(190)  NOT NULL,
  `phone`               VARCHAR(30)   NULL,
  `password_hash`       VARCHAR(255)  NOT NULL,
  `role`                VARCHAR(20)   NOT NULL DEFAULT 'user',
  `address`             VARCHAR(255)  NULL,
  `city`                VARCHAR(80)   NULL,
  `state`               VARCHAR(80)   NULL,
  `theme_preference`    VARCHAR(20)   NOT NULL DEFAULT 'dark',
  `push_notifications`  TINYINT(1)    NOT NULL DEFAULT 1,
  `email_notifications` TINYINT(1)    NOT NULL DEFAULT 1,
  `created_at`          DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at`          DATETIME(6)   NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
                                        ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_users_email` (`email`),
  KEY `ix_users_email` (`email`),
  CONSTRAINT `chk_users_role` CHECK (`role` IN ('user', 'admin')),
  CONSTRAINT `chk_users_theme` CHECK (`theme_preference` IN ('dark', 'light', 'system'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 2. vehicles
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `vehicles`;
CREATE TABLE `vehicles` (
  `id`                  INT          NOT NULL AUTO_INCREMENT,
  `user_id`             INT          NOT NULL,
  `registration_number` VARCHAR(30)  NOT NULL,
  `make`                VARCHAR(80)  NULL,
  `model`               VARCHAR(80)  NULL,
  `vehicle_type`        VARCHAR(40)  NULL DEFAULT 'car',
  `manufacture_year`    INT          NULL,
  `color`               VARCHAR(40)  NULL,
  `created_at`          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at`          DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
                                      ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_vehicle_user_registration` (`user_id`, `registration_number`),
  KEY `ix_vehicles_user_id` (`user_id`),
  KEY `ix_vehicles_registration_number` (`registration_number`),
  CONSTRAINT `fk_vehicles_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `chk_vehicles_year` CHECK (`manufacture_year` IS NULL
    OR (`manufacture_year` BETWEEN 1950 AND 2100))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 3. insurance_policies
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `insurance_policies`;
CREATE TABLE `insurance_policies` (
  `id`               INT            NOT NULL AUTO_INCREMENT,
  `user_id`          INT            NOT NULL,
  `vehicle_id`       INT            NULL,
  `policy_number`    VARCHAR(80)    NOT NULL,
  `insurer_name`     VARCHAR(120)   NULL,
  `policy_type`      VARCHAR(60)    NULL DEFAULT 'comprehensive',
  `start_date`       DATE           NULL,
  `end_date`         DATE           NULL,
  `coverage_amount`  DECIMAL(14, 2) NULL,
  `deductible`       DECIMAL(12, 2) NULL DEFAULT 0.00,
  `status`           VARCHAR(30)    NOT NULL DEFAULT 'active',
  `coverage_details` JSON           NULL,
  `created_at`       DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at`       DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
                                      ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_insurance_policies_policy_number` (`policy_number`),
  KEY `ix_policies_user_id` (`user_id`),
  KEY `ix_policies_vehicle_id` (`vehicle_id`),
  KEY `ix_policies_policy_number` (`policy_number`),
  CONSTRAINT `fk_policies_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_policies_vehicle`
    FOREIGN KEY (`vehicle_id`) REFERENCES `vehicles` (`id`) ON DELETE SET NULL,
  CONSTRAINT `chk_policy_dates` CHECK (`end_date` IS NULL OR `start_date` IS NULL
    OR `end_date` > `start_date`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 4. claims
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `claims`;
CREATE TABLE `claims` (
  `id`                    INT            NOT NULL AUTO_INCREMENT,
  `claim_reference`       VARCHAR(40)    NOT NULL,
  `user_id`               INT            NOT NULL,
  `vehicle_id`            INT            NULL,
  `policy_id`             INT            NULL,
  `policy_number`         VARCHAR(80)    NOT NULL,
  `vehicle_registration`  VARCHAR(30)    NOT NULL,
  `vehicle_model`         VARCHAR(120)   NULL,
  `vehicle_type`          VARCHAR(40)    NULL DEFAULT 'car',
  `accident_date`         DATE           NOT NULL,
  `accident_time`         TIME           NULL,
  `accident_location`     VARCHAR(255)   NOT NULL,
  `accident_description`  TEXT           NOT NULL,
  `accident_type`         VARCHAR(40)    NULL DEFAULT 'collision',
  `contact_phone`         VARCHAR(30)    NULL,
  `contact_email`         VARCHAR(190)   NULL,
  `status`                VARCHAR(40)    NOT NULL DEFAULT 'submitted',
  `estimated_repair_cost` DECIMAL(14, 2) NULL,
  `risk_level`            VARCHAR(20)    NULL,
  `risk_score`            FLOAT          NULL,
  `policy_validation`     JSON           NULL,
  `decision_notes`        TEXT           NULL,
  `decided_by`            VARCHAR(120)   NULL,
  `decided_at`            DATETIME(6)    NULL,
  `created_at`            DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  `updated_at`            DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6)
                                          ON UPDATE CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  UNIQUE KEY `uq_claims_claim_reference` (`claim_reference`),
  KEY `ix_claims_user_id` (`user_id`),
  KEY `ix_claims_status` (`status`),
  KEY `ix_claims_claim_reference` (`claim_reference`),
  KEY `ix_claims_vehicle_registration` (`vehicle_registration`),
  KEY `ix_claims_policy_number` (`policy_number`),
  KEY `ix_claims_created_at` (`created_at`),
  CONSTRAINT `fk_claims_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_claims_vehicle`
    FOREIGN KEY (`vehicle_id`) REFERENCES `vehicles` (`id`) ON DELETE SET NULL,
  CONSTRAINT `fk_claims_policy`
    FOREIGN KEY (`policy_id`) REFERENCES `insurance_policies` (`id`) ON DELETE SET NULL,
  CONSTRAINT `chk_claims_status` CHECK (`status` IN (
    'submitted', 'documents_verification', 'ai_assessment',
    'evidence_verification', 'under_review', 'approved', 'rejected')),
  CONSTRAINT `chk_claims_risk` CHECK (`risk_level` IS NULL
    OR `risk_level` IN ('low', 'medium', 'high'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 5. claim_documents
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `claim_documents`;
CREATE TABLE `claim_documents` (
  `id`                  INT          NOT NULL AUTO_INCREMENT,
  `claim_id`            INT          NOT NULL,
  `doc_type`            VARCHAR(40)  NOT NULL,
  `file_name`           VARCHAR(255) NOT NULL,
  `file_path`           VARCHAR(500) NOT NULL,
  `mime_type`           VARCHAR(120) NULL,
  `file_size`           INT          NULL,
  `ocr_text`            LONGTEXT     NULL,
  `ocr_fields`          JSON         NULL,
  `verification_status` VARCHAR(40)  NOT NULL DEFAULT 'pending',
  `readability_score`   FLOAT        NULL,
  `engine`              VARCHAR(60)  NULL,
  `mode`                VARCHAR(20)  NULL DEFAULT 'real',
  `notes`               TEXT         NULL,
  `uploaded_at`         DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_claim_documents_claim_id` (`claim_id`),
  CONSTRAINT `fk_claim_documents_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE,
  CONSTRAINT `chk_document_type` CHECK (`doc_type` IN (
    'rc', 'driving_licence', 'insurance_policy', 'damage_photo',
    'supporting_evidence', 'fir', 'repair_invoice'))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 6. damage_assessments
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `damage_assessments`;
CREATE TABLE `damage_assessments` (
  `id`         INT          NOT NULL AUTO_INCREMENT,
  `claim_id`   INT          NOT NULL,
  `image_path` VARCHAR(500) NULL,
  `category`   VARCHAR(60)  NOT NULL,
  `confidence` FLOAT        NOT NULL DEFAULT 0.0,
  `severity`   VARCHAR(20)  NULL DEFAULT 'moderate',
  `location`   VARCHAR(120) NULL,
  `scores`     JSON         NULL,
  `engine`     VARCHAR(80)  NULL,
  `mode`       VARCHAR(20)  NULL DEFAULT 'real',
  `notes`      TEXT         NULL,
  `created_at` DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_damage_assessments_claim_id` (`claim_id`),
  CONSTRAINT `fk_damage_assessments_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE,
  CONSTRAINT `chk_damage_category` CHECK (`category` IN (
    'scratch', 'dent', 'broken_glass', 'bumper_damage', 'other_damage')),
  CONSTRAINT `chk_damage_severity` CHECK (`severity` IN (
    'none', 'minor', 'moderate', 'severe')),
  CONSTRAINT `chk_damage_confidence` CHECK (`confidence` BETWEEN 0 AND 1)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 7. evidence_checks
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `evidence_checks`;
CREATE TABLE `evidence_checks` (
  `id`           INT         NOT NULL AUTO_INCREMENT,
  `claim_id`     INT         NOT NULL,
  `completeness` FLOAT       NOT NULL DEFAULT 0.0,
  `status`       VARCHAR(30) NOT NULL DEFAULT 'incomplete',
  `checklist`    JSON        NULL,
  `missing`      JSON        NULL,
  `actions`      JSON        NULL,
  `mode`         VARCHAR(20) NULL DEFAULT 'rule_based',
  `created_at`   DATETIME(6) NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_evidence_checks_claim_id` (`claim_id`),
  CONSTRAINT `fk_evidence_checks_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE,
  CONSTRAINT `chk_evidence_completeness` CHECK (`completeness` BETWEEN 0 AND 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 8. fraud_assessments
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `fraud_assessments`;
CREATE TABLE `fraud_assessments` (
  `id`          INT          NOT NULL AUTO_INCREMENT,
  `claim_id`    INT          NOT NULL,
  `risk_score`  FLOAT        NOT NULL DEFAULT 0.0,
  `risk_level`  VARCHAR(20)  NOT NULL DEFAULT 'low',
  `indicators`  JSON         NULL,
  `model_name`  VARCHAR(120) NULL,
  `mode`        VARCHAR(40)  NULL DEFAULT 'rules',
  `created_at`  DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_fraud_assessments_claim_id` (`claim_id`),
  CONSTRAINT `fk_fraud_assessments_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE,
  CONSTRAINT `chk_fraud_risk_level` CHECK (`risk_level` IN ('low', 'medium', 'high')),
  CONSTRAINT `chk_fraud_score` CHECK (`risk_score` BETWEEN 0 AND 100)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 9. repair_estimates
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `repair_estimates`;
CREATE TABLE `repair_estimates` (
  `id`           INT            NOT NULL AUTO_INCREMENT,
  `claim_id`     INT            NOT NULL,
  `currency`     VARCHAR(8)     NULL DEFAULT 'INR',
  `line_items`   JSON           NULL,
  `subtotal`     DECIMAL(14, 2) NULL DEFAULT 0.00,
  `labor_cost`   DECIMAL(14, 2) NULL DEFAULT 0.00,
  `tax_amount`   DECIMAL(14, 2) NULL DEFAULT 0.00,
  `total_amount` DECIMAL(14, 2) NULL DEFAULT 0.00,
  `disclaimer`   TEXT           NULL,
  `mode`         VARCHAR(40)    NULL DEFAULT 'configured_cost_table',
  `created_at`   DATETIME(6)    NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_repair_estimates_claim_id` (`claim_id`),
  CONSTRAINT `fk_repair_estimates_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 10. claim_status_history
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `claim_status_history`;
CREATE TABLE `claim_status_history` (
  `id`         INT          NOT NULL AUTO_INCREMENT,
  `claim_id`   INT          NOT NULL,
  `status`     VARCHAR(40)  NOT NULL,
  `note`       TEXT         NULL,
  `actor`      VARCHAR(120) NULL DEFAULT 'system',
  `created_at` DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_claim_status_history_claim_id` (`claim_id`),
  CONSTRAINT `fk_claim_status_history_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ---------------------------------------------------------------------------
-- 11. notifications
-- ---------------------------------------------------------------------------
DROP TABLE IF EXISTS `notifications`;
CREATE TABLE `notifications` (
  `id`         INT          NOT NULL AUTO_INCREMENT,
  `user_id`    INT          NOT NULL,
  `claim_id`   INT          NULL,
  `title`      VARCHAR(160) NOT NULL,
  `message`    TEXT         NOT NULL,
  `type`       VARCHAR(40)  NOT NULL DEFAULT 'info',
  `is_read`    TINYINT(1)   NOT NULL DEFAULT 0,
  `created_at` DATETIME(6)  NOT NULL DEFAULT CURRENT_TIMESTAMP(6),
  PRIMARY KEY (`id`),
  KEY `ix_notifications_user_id` (`user_id`),
  KEY `ix_notifications_claim_id` (`claim_id`),
  KEY `ix_notifications_created_at` (`created_at`),
  CONSTRAINT `fk_notifications_user`
    FOREIGN KEY (`user_id`) REFERENCES `users` (`id`) ON DELETE CASCADE,
  CONSTRAINT `fk_notifications_claim`
    FOREIGN KEY (`claim_id`) REFERENCES `claims` (`id`) ON DELETE CASCADE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;

-- ===========================================================================
--  Optional: demo account is created by the backend seed script instead:
--      cd backend && python seed.py
--  Credentials: demo@claimshield.ai / Demo@1234
-- ===========================================================================
