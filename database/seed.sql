-- ============================================================
-- QuranClass — Seed Data
-- Run AFTER schema.sql
-- Default admin password: Admin@1234  (bcrypt hash below)
-- Change this immediately after first login
-- ============================================================

-- Default admin account
-- Password: Admin@1234
INSERT INTO users (full_name, username, email, password_hash, role, status, must_change_pwd)
VALUES (
    'System Administrator',
    'admin',
    'admin@quranclass.local',
    '$2b$12$Ot9b2.nJyk0HjD9O5om3J.MBNjtbQVqcaOl8r80ArvCcumOVhrGB.',
    'admin',
    'active',
    0   -- admin does not need to change password on first login
);

-- Default system settings
INSERT INTO settings (setting_key, value, description) VALUES
('system_name',         'QuranClass',           'Application display name'),
('default_currency',    'ETB',                  'Default currency for salary'),
('timezone',            'Africa/Addis_Ababa',   'System timezone'),
('mid_month_rule',      'count_at_end',         'How to count students for mid-month changes: count_at_end | count_at_start | full_month | prorate'),
('telegram_bot_token',  '',                     'Telegram Bot API token'),
('telegram_bot_username','',                    'Telegram Bot username (without @)');
