# ERD — قاعدة بيانات SQLite
## قواعد التخزين
معرفات INTEGER PRIMARY KEY محلية؛ TEXT للتواريخ ISO؛ INTEGER للمنطقي 0/1؛ FK وCHECK وUNIQUE؛ `PRAGMA foreign_keys=ON`. جميع الجداول المرجعية لها organization_id باستثناء المؤسسات. البيانات الأساسية لا تحذف إن كانت مرتبطة. حقول التدقيق timestamps UTC. القواعد أدناه تصميم مبدئي ينفذ عبر Drift migrations وليس SQL منفذاً هنا.
## مخطط العلاقات
```mermaid
erDiagram
 ORGANIZATIONS ||--o{ TASKS : owns
 ORGANIZATIONS ||--o{ BENEFICIARIES : owns
 ORGANIZATIONS ||--o{ EMPLOYEES : owns
 ORGANIZATIONS ||--o{ CATEGORIES : owns
 ORGANIZATIONS ||--o{ PROJECTS : owns
 TASKS ||--o{ TASK_BENEFICIARIES : has
 BENEFICIARIES ||--o{ TASK_BENEFICIARIES : linked
 TASKS ||--o{ TASK_EMPLOYEES : has
 EMPLOYEES ||--o{ TASK_EMPLOYEES : linked
 CATEGORIES ||--o{ TASKS : classifies
 PROJECTS o|--o{ TASKS : groups
 TASKS ||--o| TASK_ATTACHMENTS : photo
 TASKS ||--o{ REMINDERS : schedules
 REMINDERS ||--o{ REMINDER_LOGS : logs
 TASKS ||--o{ TASK_AUDIT_LOGS : audits
 TASKS ||--o{ TASK_STATUS_HISTORY : tracks
 RECURRENCE_RULES o|--o{ TASKS : generates
```
## قاموس البيانات
| الجدول | الحقول الأساسية والقيود |
|---|---|
| organizations | id PK, name NOT NULL, description nullable, is_active DEFAULT 1, created_at, updated_at |
| beneficiaries | id PK, organization_id FK, name NOT NULL, is_active, created_at, updated_at, UNIQUE(org,name normalized) |
| employees | id PK, organization_id FK, name, is_active, timestamps, unique org/name؛ لا أدوار حسابات |
| categories | id PK, organization_id FK, name, is_active, timestamps |
| projects | id PK, organization_id FK, name, description nullable, is_active, timestamps |
| tasks | id PK, organization_id FK, description NOT NULL, category_id FK nullable مؤقتاً، project_id FK nullable, task_date TEXT NOT NULL, status CHECK pending/in_progress/completed/cancelled, priority CHECK low/normal/high/urgent, progress INTEGER nullable CHECK 0..100, is_pinned, notes nullable مقترح, completion_date nullable, completed_at nullable, cancelled_at nullable, cancellation_reason nullable, created_at, updated_at, recurrence_rule_id nullable, occurrence_key nullable, UNIQUE(recurrence_rule_id,occurrence_key) |
| task_beneficiaries | task_id FK, beneficiary_id FK, PRIMARY KEY(task_id,beneficiary_id) |
| task_employees | task_id FK, employee_id FK, PRIMARY KEY(task_id,employee_id) |
| task_attachments | task_id PK/FK, relative_path, mime_type, bytes, created_at؛ صورة واحدة |
| reminders | id PK, task_id FK, scheduled_at_utc, timezone_id, status CHECK pending/fired/snoozed/dismissed/cancelled, is_pinned, notification_id UNIQUE, snooze_count DEFAULT 0, revision DEFAULT 0, created_at, updated_at |
| recurrence_rules | id PK, organization_id FK, template_task_id FK nullable, frequency, interval CHECK >0, weekdays_mask nullable, day_of_month nullable, month_of_year nullable, local_time, timezone_id, start_date, end_date nullable, is_active, next_occurrence_key nullable, created_at, updated_at |
| reminder_logs | id PK, reminder_id FK, event_type, event_at, old_schedule nullable, new_schedule nullable, action_key UNIQUE nullable, metadata_json nullable |
| task_status_history | id PK, task_id FK, from_status nullable, to_status, event_at, reason nullable, source |
| task_audit_logs | id PK, task_id FK, action, before_json nullable, after_json nullable, event_at, source |
| app_settings | key TEXT PK, value_json TEXT, updated_at؛ لا PIN خام |
| daily_summary_settings | kind PK morning/evening, enabled, local_time, timezone_id, notification_id UNIQUE |
| notification_outbox | id PK, notification_id, operation schedule/cancel, payload_json, revision, attempts, last_error nullable, created_at, processed_at nullable |
## الفهارس
`tasks(organization_id,task_date,status)`, `tasks(organization_id,completion_date)`, `tasks(organization_id,is_pinned)`, `tasks(category_id)`, `tasks(project_id)`, `reminders(status,scheduled_at_utc)`, reverse indexes على beneficiary_id وemployee_id، وسجلات `(task_id,event_at)` و`(reminder_id,event_at)`. قياس EXPLAIN QUERY PLAN قبل إضافة فهارس أخرى.
## سلامة المؤسسات
FK مركب `(id,organization_id)` للسجلات المرجعية حيث أمكن، وإلا triggers تتحقق من مطابقة المؤسسة عند إدخال/تعديل الربط، بالإضافة إلى تحقق repository. لا يكفي فلتر UI. لكل ربط FK للمهمة والمرجع؛ إيقاف السجل لا يكسر FK.
## مثال DDL لجزء حرج
```sql
CREATE TABLE organizations (
 id INTEGER PRIMARY KEY, name TEXT NOT NULL CHECK(length(trim(name))>0),
 description TEXT, is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)),
 created_at TEXT NOT NULL, updated_at TEXT NOT NULL
);
CREATE TABLE tasks (
 id INTEGER PRIMARY KEY, organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
 description TEXT NOT NULL CHECK(length(trim(description))>0), task_date TEXT NOT NULL,
 status TEXT NOT NULL CHECK(status IN ('pending','in_progress','completed','cancelled')),
 priority TEXT NOT NULL DEFAULT 'normal' CHECK(priority IN ('low','normal','high','urgent')),
 progress INTEGER CHECK(progress BETWEEN 0 AND 100),
 completion_date TEXT, completed_at TEXT, cancelled_at TEXT,
 created_at TEXT NOT NULL, updated_at TEXT NOT NULL,
 CHECK(status!='completed' OR (completion_date IS NOT NULL AND completed_at IS NOT NULL AND progress IS 100))
);
```
هذا المثال مختصر؛ قاموس البيانات هو مرجع الحقول الكاملة. أضف migrations واختبارات القيود والربط الفعلي.
## المعاملات
إنشاء مهمة + روابط + تذكيرات + سجل + outbox في معاملة واحدة. تنفيذ الإشعار الخارجي بعد commit؛ إعادة المحاولة idempotent. الصور: نسخ مؤقت ثم تثبيت ملف قبل commit، تنظيف عند الفشل وبعد الاستبدال؛ مسارات نسبية دون كشف ملفات المستخدم. لا تخزين BLOB مقترحاً.
## الاستعلامات
استخدم EXISTS لمرشحات many-to-many كي لا تتكرر المهام؛ `COUNT(DISTINCT tasks.id)` عند join؛ الاستعلام الأساسي يفرض المؤسسة. لا interpolating للنصوص في SQL؛ parameter binding. استخدم normalized search key للعربية دون تغيير النص الأصلي.
