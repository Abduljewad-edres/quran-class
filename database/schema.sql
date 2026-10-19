-- ============================================================
-- QuranClass Management System — MySQL Database Schema
-- Version: 1.0
-- ============================================================

SET FOREIGN_KEY_CHECKS = 0;
SET SQL_MODE = 'STRICT_TRANS_TABLES,NO_ZERO_IN_DATE,NO_ZERO_DATE,ERROR_FOR_DIVISION_BY_ZERO,NO_ENGINE_SUBSTITUTION';

-- ============================================================
-- 1. USERS
-- Central authentication table for all roles (admin, teacher)
-- ============================================================
CREATE TABLE IF NOT EXISTS users (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    full_name       VARCHAR(100)        NOT NULL,
    username        VARCHAR(50)         NOT NULL UNIQUE,
    email           VARCHAR(150)                 UNIQUE,
    password_hash   VARCHAR(255)        NOT NULL,
    role            ENUM('admin','teacher')      NOT NULL,
    status          ENUM('active','inactive','suspended') NOT NULL DEFAULT 'active',
    must_change_pwd TINYINT(1)          NOT NULL DEFAULT 1,   -- force reset on first login
    last_login_at   DATETIME                     NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_role   (role),
    INDEX idx_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 2. TEACHERS
-- Extended profile linked to a users row (role = 'teacher')
-- ============================================================
CREATE TABLE IF NOT EXISTS teachers (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id             INT UNSIGNED        NOT NULL UNIQUE,
    phone               VARCHAR(20)                  NULL,
    telegram_username   VARCHAR(100)                 NULL,
    specialization      ENUM('hifz','qaida','nethor','tajweed','recitation','other') NOT NULL DEFAULT 'other',
    teaching_days       SET('Mon','Tue','Wed','Thu','Fri','Sat','Sun')               NOT NULL,
    teaching_time       TIME                         NULL,   -- e.g. 18:00:00
    monthly_rate        DECIMAL(10,2)       NOT NULL DEFAULT 0.00,  -- ETB per active student
    notes               TEXT                         NULL,
    created_at          DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_teacher_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_specialization (specialization)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 3. GROUPS
-- Teaching groups (e.g. "Hifz Evening")
-- A group belongs to one teacher
-- ============================================================
CREATE TABLE IF NOT EXISTS groups (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id      INT UNSIGNED        NOT NULL,
    name            VARCHAR(100)        NOT NULL,
    learning_type   ENUM('hifz','qaida','nethor','tajweed','recitation','other') NOT NULL DEFAULT 'other',
    teaching_days   SET('Mon','Tue','Wed','Thu','Fri','Sat','Sun')               NOT NULL,
    teaching_time   TIME                         NULL,
    description     TEXT                         NULL,
    status          ENUM('active','inactive')    NOT NULL DEFAULT 'active',
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_group_teacher FOREIGN KEY (teacher_id) REFERENCES teachers(id) ON DELETE CASCADE,
    INDEX idx_group_teacher (teacher_id),
    INDEX idx_group_status  (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 4. STUDENTS
-- Created by admin; not a login user in Phase 1
-- ============================================================
CREATE TABLE IF NOT EXISTS students (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    full_name           VARCHAR(100)        NOT NULL,
    phone               VARCHAR(20)                  NULL,
    guardian_name       VARCHAR(100)                 NULL,
    guardian_phone      VARCHAR(20)                  NULL,
    learning_type       ENUM('hifz','qaida','nethor','tajweed','recitation','other') NOT NULL DEFAULT 'other',
    status              ENUM('active','inactive','transferred','dropped') NOT NULL DEFAULT 'active',
    notes               TEXT                         NULL,
    created_at          DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    INDEX idx_student_status (status),
    FULLTEXT INDEX ft_student_name (full_name)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 5. STUDENT ASSIGNMENTS
-- Links a student → teacher → group
-- Keeps full history (effective dates, end dates)
-- This is the source of truth for salary calculation
-- ============================================================
CREATE TABLE IF NOT EXISTS student_assignments (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id      INT UNSIGNED        NOT NULL,
    teacher_id      INT UNSIGNED        NOT NULL,
    group_id        INT UNSIGNED                 NULL,    -- optional; a student can be ungrouped
    assigned_by     INT UNSIGNED        NOT NULL,        -- users.id of the admin
    teaching_days   SET('Mon','Tue','Wed','Thu','Fri','Sat','Sun') NOT NULL,
    teaching_time   TIME                         NULL,
    effective_date  DATE                NOT NULL,        -- when assignment starts
    end_date        DATE                         NULL,   -- NULL = still active
    status          ENUM('active','transferred','ended') NOT NULL DEFAULT 'active',
    notes           TEXT                         NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_sa_student  FOREIGN KEY (student_id)  REFERENCES students(id) ON DELETE CASCADE,
    CONSTRAINT fk_sa_teacher  FOREIGN KEY (teacher_id)  REFERENCES teachers(id) ON DELETE CASCADE,
    CONSTRAINT fk_sa_group    FOREIGN KEY (group_id)    REFERENCES groups(id)   ON DELETE SET NULL,
    CONSTRAINT fk_sa_assigned FOREIGN KEY (assigned_by) REFERENCES users(id),

    INDEX idx_sa_student  (student_id),
    INDEX idx_sa_teacher  (teacher_id),
    INDEX idx_sa_group    (group_id),
    INDEX idx_sa_status   (status),
    INDEX idx_sa_dates    (effective_date, end_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 6. ATTENDANCE
-- One record per student per scheduled day
-- Enforced via unique constraint
-- ============================================================
CREATE TABLE IF NOT EXISTS attendance (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id      INT UNSIGNED        NOT NULL,
    teacher_id      INT UNSIGNED        NOT NULL,   -- denormalized for fast teacher queries
    group_id        INT UNSIGNED                 NULL,
    assignment_id   INT UNSIGNED        NOT NULL,   -- which assignment was active
    attendance_date DATE                NOT NULL,
    status          ENUM('present','absent','permitted') NOT NULL,
    marked_by       INT UNSIGNED        NOT NULL,   -- users.id (teacher or admin)
    notes           TEXT                         NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- One record per student per date
    CONSTRAINT uq_attendance_student_date UNIQUE (student_id, attendance_date),

    CONSTRAINT fk_att_student    FOREIGN KEY (student_id)    REFERENCES students(id) ON DELETE CASCADE,
    CONSTRAINT fk_att_teacher    FOREIGN KEY (teacher_id)    REFERENCES teachers(id) ON DELETE CASCADE,
    CONSTRAINT fk_att_group      FOREIGN KEY (group_id)      REFERENCES groups(id)   ON DELETE SET NULL,
    CONSTRAINT fk_att_assignment FOREIGN KEY (assignment_id) REFERENCES student_assignments(id),
    CONSTRAINT fk_att_marked_by  FOREIGN KEY (marked_by)     REFERENCES users(id),

    INDEX idx_att_teacher_date (teacher_id, attendance_date),
    INDEX idx_att_student_date (student_id, attendance_date),
    INDEX idx_att_date         (attendance_date),
    INDEX idx_att_status       (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 7. SALARY RATES
-- Configurable rate per teacher (ETB per active student per month)
-- Tracks rate history so past salaries remain accurate
-- ============================================================
CREATE TABLE IF NOT EXISTS salary_rates (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id      INT UNSIGNED        NOT NULL,
    rate_per_student DECIMAL(10,2)      NOT NULL,   -- ETB
    effective_from  DATE                NOT NULL,
    effective_to    DATE                         NULL,  -- NULL = current rate
    set_by          INT UNSIGNED        NOT NULL,       -- admin users.id
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_sr_teacher FOREIGN KEY (teacher_id) REFERENCES teachers(id) ON DELETE CASCADE,
    CONSTRAINT fk_sr_set_by  FOREIGN KEY (set_by)     REFERENCES users(id),

    INDEX idx_sr_teacher (teacher_id),
    INDEX idx_sr_dates   (effective_from, effective_to)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 8. SALARY RECORDS
-- Monthly salary snapshot per teacher
-- Calculated: active_students × rate_per_student
-- ============================================================
CREATE TABLE IF NOT EXISTS salary_records (
    id                  INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id          INT UNSIGNED        NOT NULL,
    salary_month        DATE                NOT NULL,   -- stored as first day of month: 2026-09-01
    active_students     INT UNSIGNED        NOT NULL DEFAULT 0,
    rate_per_student    DECIMAL(10,2)       NOT NULL,
    total_salary        DECIMAL(12,2)       NOT NULL,   -- = active_students × rate_per_student
    mid_month_rule      ENUM('full_month','prorate','count_at_start','count_at_end') NOT NULL DEFAULT 'count_at_end',
    status              ENUM('pending','paid','cancelled') NOT NULL DEFAULT 'pending',
    notes               TEXT                         NULL,
    generated_by        INT UNSIGNED        NOT NULL,   -- admin users.id
    generated_at        DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at          DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    -- Only one salary record per teacher per month
    CONSTRAINT uq_salary_teacher_month UNIQUE (teacher_id, salary_month),

    CONSTRAINT fk_sal_teacher      FOREIGN KEY (teacher_id)   REFERENCES teachers(id) ON DELETE CASCADE,
    CONSTRAINT fk_sal_generated_by FOREIGN KEY (generated_by) REFERENCES users(id),

    INDEX idx_sal_teacher (teacher_id),
    INDEX idx_sal_month   (salary_month),
    INDEX idx_sal_status  (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 9. SALARY PAYMENTS
-- Payment event against a salary record
-- ============================================================
CREATE TABLE IF NOT EXISTS salary_payments (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    salary_id       INT UNSIGNED        NOT NULL,
    amount_paid     DECIMAL(12,2)       NOT NULL,
    payment_date    DATE                NOT NULL,
    payment_method  VARCHAR(50)                  NULL,   -- e.g. 'bank_transfer', 'cash', 'telebirr'
    reference_no    VARCHAR(100)                 NULL,
    paid_by         INT UNSIGNED        NOT NULL,        -- admin users.id
    notes           TEXT                         NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_sp_salary  FOREIGN KEY (salary_id) REFERENCES salary_records(id) ON DELETE CASCADE,
    CONSTRAINT fk_sp_paid_by FOREIGN KEY (paid_by)   REFERENCES users(id),

    INDEX idx_sp_salary (salary_id),
    INDEX idx_sp_date   (payment_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 10. PERMISSIONS (Leave / Schedule Change requests)
-- Submitted by teachers; reviewed by admin
-- ============================================================
CREATE TABLE IF NOT EXISTS permissions (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id      INT UNSIGNED        NOT NULL,
    type            ENUM('leave','schedule_change','class_cancellation','student_issue','emergency','other') NOT NULL,
    request_date    DATE                NOT NULL,   -- the date the event is for
    reason          TEXT                NOT NULL,
    status          ENUM('pending','approved','rejected','cancelled') NOT NULL DEFAULT 'pending',
    reviewed_by     INT UNSIGNED                 NULL,   -- admin users.id
    reviewed_at     DATETIME                     NULL,
    review_notes    TEXT                         NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_perm_teacher     FOREIGN KEY (teacher_id)  REFERENCES teachers(id) ON DELETE CASCADE,
    CONSTRAINT fk_perm_reviewed_by FOREIGN KEY (reviewed_by) REFERENCES users(id),

    INDEX idx_perm_teacher (teacher_id),
    INDEX idx_perm_status  (status),
    INDEX idx_perm_date    (request_date)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 11. TELEGRAM ACCOUNTS
-- One Telegram connection per student
-- chat_id is obtained via the bot /start flow
-- ============================================================
CREATE TABLE IF NOT EXISTS telegram_accounts (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    student_id      INT UNSIGNED        NOT NULL UNIQUE,
    telegram_username VARCHAR(100)               NULL,
    chat_id         BIGINT                       NULL UNIQUE,  -- set after /start handshake
    connected       TINYINT(1)          NOT NULL DEFAULT 0,
    connected_at    DATETIME                     NULL,
    last_message_at DATETIME                     NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_tg_student FOREIGN KEY (student_id) REFERENCES students(id) ON DELETE CASCADE,
    INDEX idx_tg_connected (connected)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 12. ZOOM MESSAGES
-- Log of every Zoom link sent through the Telegram bot
-- ============================================================
CREATE TABLE IF NOT EXISTS zoom_messages (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    teacher_id      INT UNSIGNED        NOT NULL,
    zoom_link       VARCHAR(500)        NOT NULL,
    sent_at         DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,
    notes           TEXT                         NULL,

    CONSTRAINT fk_zm_teacher FOREIGN KEY (teacher_id) REFERENCES teachers(id) ON DELETE CASCADE,
    INDEX idx_zm_teacher (teacher_id),
    INDEX idx_zm_sent_at (sent_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 13. ZOOM MESSAGE RECIPIENTS
-- Per-student delivery status for each zoom message batch
-- ============================================================
CREATE TABLE IF NOT EXISTS zoom_message_recipients (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    zoom_message_id INT UNSIGNED        NOT NULL,
    student_id      INT UNSIGNED        NOT NULL,
    telegram_chat_id BIGINT                      NULL,
    status          ENUM('sent','failed','not_connected') NOT NULL DEFAULT 'not_connected',
    sent_at         DATETIME                     NULL,
    error_message   VARCHAR(500)                 NULL,

    CONSTRAINT fk_zmr_message FOREIGN KEY (zoom_message_id) REFERENCES zoom_messages(id) ON DELETE CASCADE,
    CONSTRAINT fk_zmr_student FOREIGN KEY (student_id)      REFERENCES students(id) ON DELETE CASCADE,

    UNIQUE KEY uq_zmr_msg_student (zoom_message_id, student_id),
    INDEX idx_zmr_status (status)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 14. NOTIFICATIONS
-- In-app notifications for teachers and admin
-- ============================================================
CREATE TABLE IF NOT EXISTS notifications (
    id              INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    user_id         INT UNSIGNED        NOT NULL,   -- recipient
    type            ENUM(
                        'student_assigned',
                        'permission_approved',
                        'permission_rejected',
                        'salary_generated',
                        'salary_paid',
                        'telegram_failure',
                        'attendance_update',
                        'announcement'
                    )                   NOT NULL,
    title           VARCHAR(200)        NOT NULL,
    body            TEXT                         NULL,
    is_read         TINYINT(1)          NOT NULL DEFAULT 0,
    related_type    VARCHAR(50)                  NULL,   -- e.g. 'permission', 'salary'
    related_id      INT UNSIGNED                 NULL,   -- FK to related record
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT fk_notif_user FOREIGN KEY (user_id) REFERENCES users(id) ON DELETE CASCADE,
    INDEX idx_notif_user    (user_id),
    INDEX idx_notif_is_read (is_read),
    INDEX idx_notif_created (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 15. AUDIT LOGS
-- Immutable record of important system actions
-- ============================================================
CREATE TABLE IF NOT EXISTS audit_logs (
    id              BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    actor_id        INT UNSIGNED                 NULL,   -- users.id; NULL = system
    actor_role      ENUM('admin','teacher','system') NULL,
    action          VARCHAR(100)        NOT NULL,        -- e.g. 'create_teacher', 'mark_attendance'
    entity_type     VARCHAR(50)                  NULL,   -- e.g. 'teacher', 'student'
    entity_id       INT UNSIGNED                 NULL,
    description     TEXT                         NULL,
    ip_address      VARCHAR(45)                  NULL,
    user_agent      VARCHAR(500)                 NULL,
    created_at      DATETIME            NOT NULL DEFAULT CURRENT_TIMESTAMP,

    INDEX idx_al_actor      (actor_id),
    INDEX idx_al_action     (action),
    INDEX idx_al_entity     (entity_type, entity_id),
    INDEX idx_al_created_at (created_at)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

-- ============================================================
-- 16. SETTINGS
-- Key-value store for configurable system settings
-- ============================================================
CREATE TABLE IF NOT EXISTS settings (
    id          INT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
    setting_key VARCHAR(100) NOT NULL UNIQUE,
    value       TEXT                  NULL,
    description VARCHAR(300)          NULL,
    updated_by  INT UNSIGNED          NULL,
    updated_at  DATETIME     NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,

    CONSTRAINT fk_settings_user FOREIGN KEY (updated_by) REFERENCES users(id) ON DELETE SET NULL
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;

SET FOREIGN_KEY_CHECKS = 1;
