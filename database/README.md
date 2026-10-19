# QuranClass — Database Design

## Tables Overview

| Table | Purpose |
|---|---|
| `users` | Auth for admin + teachers (bcrypt password, JWT) |
| `teachers` | Extended teacher profile linked to `users` |
| `groups` | Teaching groups per teacher |
| `students` | Student records (no login in Phase 1) |
| `student_assignments` | Student → Teacher → Group assignments with history |
| `attendance` | Daily attendance per student (one record per student per day) |
| `salary_rates` | Rate history per teacher (ETB/student/month) |
| `salary_records` | Monthly salary snapshot (active students × rate) |
| `salary_payments` | Payment events against a salary record |
| `permissions` | Teacher leave/schedule requests with admin review |
| `telegram_accounts` | Student Telegram connection (chat_id stored after /start) |
| `zoom_messages` | Zoom link broadcast log per teacher |
| `zoom_message_recipients` | Per-student delivery status (sent/failed/not_connected) |
| `notifications` | In-app notifications for teachers and admin |
| `audit_logs` | Immutable log of all important actions |
| `settings` | Key-value system config (bot token, currency, mid-month rule) |

## Key Design Decisions

### student_assignments — history table
A student has one *active* assignment at a time but the table keeps all past records.
Salary calculation queries this table to count active students per teacher at any point in time.

### salary_records — configurable mid-month rule
The `mid_month_rule` column (and the `settings` table default) supports:
- `count_at_end` — count active students at end of month (default)
- `count_at_start` — count at start of month
- `full_month` — only count students active the full month
- `prorate` — reserved for future proration logic

This avoids hard-coding an assumption before confirming with the client.

### salary_rates — rate history
Changing a teacher's rate creates a new row and closes the old one (`effective_to`).
Past salary records always reference their snapshot values so they remain accurate.

### attendance unique constraint
`UNIQUE (student_id, attendance_date)` prevents duplicate records at the database level,
not just the application level.

### telegram_accounts — chat_id flow
Telegram usernames alone cannot receive messages.
The bot /start flow stores the `chat_id`, which is required to send messages.
`connected = 1` only when `chat_id` is present.

### audit_logs — append only
Never update or delete audit log rows. The backend should only INSERT.

## Relationships

```
users
 ├── teachers (1:1 via user_id)
 │    ├── groups (1:many)
 │    ├── student_assignments (1:many)
 │    ├── attendance (1:many, denormalized teacher_id)
 │    ├── salary_rates (1:many)
 │    ├── salary_records (1:many)
 │    ├── permissions (1:many)
 │    └── zoom_messages (1:many)
 │
 └── notifications (1:many)

students
 ├── student_assignments (1:many)
 ├── attendance (1:many)
 ├── telegram_accounts (1:1)
 └── zoom_message_recipients (1:many)

salary_records
 └── salary_payments (1:many)

zoom_messages
 └── zoom_message_recipients (1:many)
```

## Setup

```bash
mysql -u root -p < database/schema.sql
mysql -u root -p quranclass < database/seed.sql
```

Default admin credentials after seed:
- Username: `admin`
- Password: `Admin@1234`

**Change the admin password immediately after first login.**
