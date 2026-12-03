/// مخطط قاعدة بيانات SQLite (الإصدار 2: إضافة ربط المشروع بالجهة اختيارياً).
abstract final class DatabaseSchema {
  static const int currentVersion = 2;

  static const List<String> upgradeV1ToV2Statements = [
    'ALTER TABLE projects ADD COLUMN beneficiary_id INTEGER',
  ];

  static const List<String> createV1Statements = [
    '''
    CREATE TABLE organizations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0 AND length(name) <= 120),
      normalized_name TEXT NOT NULL UNIQUE,
      description TEXT,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE beneficiaries (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0 AND length(name) <= 120),
      normalized_name TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(organization_id, normalized_name),
      UNIQUE(id, organization_id)
    )
    ''',
    '''
    CREATE TABLE employees (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0 AND length(name) <= 120),
      normalized_name TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(organization_id, normalized_name),
      UNIQUE(id, organization_id)
    )
    ''',
    '''
    CREATE TABLE categories (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0 AND length(name) <= 120),
      normalized_name TEXT NOT NULL,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(organization_id, normalized_name),
      UNIQUE(id, organization_id)
    )
    ''',
    '''
    CREATE TABLE projects (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
      beneficiary_id INTEGER,
      name TEXT NOT NULL CHECK(length(trim(name)) > 0 AND length(name) <= 120),
      normalized_name TEXT NOT NULL,
      description TEXT,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(organization_id, normalized_name),
      UNIQUE(id, organization_id),
      FOREIGN KEY (beneficiary_id, organization_id) REFERENCES beneficiaries(id, organization_id) ON DELETE RESTRICT
    )
    ''',
    '''
    CREATE TABLE recurrence_rules (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
      template_task_id INTEGER,
      frequency TEXT NOT NULL CHECK(frequency IN ('daily', 'weekly', 'monthly', 'yearly')),
      interval INTEGER NOT NULL DEFAULT 1 CHECK(interval > 0),
      weekdays_mask INTEGER,
      day_of_month INTEGER CHECK(day_of_month IS NULL OR day_of_month BETWEEN 1 AND 31),
      month_of_year INTEGER CHECK(month_of_year IS NULL OR month_of_year BETWEEN 1 AND 12),
      local_time TEXT NOT NULL,
      timezone_id TEXT NOT NULL,
      start_date TEXT NOT NULL,
      end_date TEXT,
      is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0, 1)),
      next_occurrence_key TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      UNIQUE(id, organization_id)
    )
    ''',
    '''
    CREATE TABLE tasks (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      organization_id INTEGER NOT NULL REFERENCES organizations(id) ON DELETE RESTRICT,
      description TEXT NOT NULL CHECK(length(trim(description)) > 0 AND length(description) <= 5000),
      normalized_description TEXT NOT NULL,
      category_id INTEGER,
      project_id INTEGER,
      task_date TEXT NOT NULL,
      status TEXT NOT NULL CHECK(status IN ('pending', 'in_progress', 'completed', 'cancelled')),
      priority TEXT NOT NULL DEFAULT 'normal' CHECK(priority IN ('low', 'normal', 'high', 'urgent')),
      progress INTEGER CHECK(progress IS NULL OR progress BETWEEN 0 AND 100),
      is_pinned INTEGER NOT NULL DEFAULT 0 CHECK(is_pinned IN (0, 1)),
      notes TEXT,
      completion_date TEXT,
      completed_at TEXT,
      cancelled_at TEXT,
      cancellation_reason TEXT,
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL,
      recurrence_rule_id INTEGER,
      occurrence_key TEXT,
      UNIQUE(recurrence_rule_id, occurrence_key),
      UNIQUE(id, organization_id),
      FOREIGN KEY (category_id, organization_id) REFERENCES categories(id, organization_id) ON DELETE RESTRICT,
      FOREIGN KEY (project_id, organization_id) REFERENCES projects(id, organization_id) ON DELETE RESTRICT,
      FOREIGN KEY (recurrence_rule_id, organization_id) REFERENCES recurrence_rules(id, organization_id) ON DELETE SET NULL,
      CHECK(status != 'completed' OR (completion_date IS NOT NULL AND completed_at IS NOT NULL AND progress = 100)),
      CHECK(status != 'cancelled' OR cancelled_at IS NOT NULL)
    )
    ''',
    '''
    CREATE TABLE task_beneficiaries (
      task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
      beneficiary_id INTEGER NOT NULL REFERENCES beneficiaries(id) ON DELETE RESTRICT,
      PRIMARY KEY (task_id, beneficiary_id)
    )
    ''',
    '''
    CREATE TABLE task_employees (
      task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
      employee_id INTEGER NOT NULL REFERENCES employees(id) ON DELETE RESTRICT,
      PRIMARY KEY (task_id, employee_id)
    )
    ''',
    '''
    CREATE TABLE task_attachments (
      task_id INTEGER PRIMARY KEY REFERENCES tasks(id) ON DELETE CASCADE,
      relative_path TEXT NOT NULL,
      mime_type TEXT NOT NULL,
      bytes INTEGER NOT NULL CHECK(bytes >= 0),
      created_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE reminders (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
      scheduled_at_utc TEXT NOT NULL,
      timezone_id TEXT NOT NULL,
      status TEXT NOT NULL CHECK(status IN ('pending', 'fired', 'snoozed', 'dismissed', 'cancelled')),
      is_pinned INTEGER NOT NULL DEFAULT 0 CHECK(is_pinned IN (0, 1)),
      notification_id INTEGER NOT NULL UNIQUE,
      snooze_count INTEGER NOT NULL DEFAULT 0 CHECK(snooze_count >= 0),
      revision INTEGER NOT NULL DEFAULT 0 CHECK(revision >= 0),
      created_at TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE reminder_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      reminder_id INTEGER NOT NULL REFERENCES reminders(id) ON DELETE CASCADE,
      event_type TEXT NOT NULL,
      event_at TEXT NOT NULL,
      old_schedule TEXT,
      new_schedule TEXT,
      action_key TEXT UNIQUE,
      metadata_json TEXT
    )
    ''',
    '''
    CREATE TABLE task_status_history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
      from_status TEXT,
      to_status TEXT NOT NULL,
      event_at TEXT NOT NULL,
      reason TEXT,
      source TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE task_audit_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      task_id INTEGER NOT NULL REFERENCES tasks(id) ON DELETE CASCADE,
      action TEXT NOT NULL,
      before_json TEXT,
      after_json TEXT,
      event_at TEXT NOT NULL,
      source TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE app_settings (
      key TEXT PRIMARY KEY,
      value_json TEXT NOT NULL,
      updated_at TEXT NOT NULL
    )
    ''',
    '''
    CREATE TABLE daily_summary_settings (
      kind TEXT PRIMARY KEY CHECK(kind IN ('morning', 'evening')),
      enabled INTEGER NOT NULL DEFAULT 0 CHECK(enabled IN (0, 1)),
      local_time TEXT NOT NULL,
      timezone_id TEXT NOT NULL,
      notification_id INTEGER NOT NULL UNIQUE
    )
    ''',
    '''
    CREATE TABLE notification_outbox (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      notification_id INTEGER NOT NULL,
      operation TEXT NOT NULL CHECK(operation IN ('schedule', 'cancel')),
      payload_json TEXT NOT NULL,
      revision INTEGER NOT NULL DEFAULT 0,
      attempts INTEGER NOT NULL DEFAULT 0,
      last_error TEXT,
      created_at TEXT NOT NULL,
      processed_at TEXT
    )
    ''',
    // Triggers لضمان فصل المؤسسات في جداول الربط many-to-many
    '''
    CREATE TRIGGER trg_task_beneficiaries_same_org_insert
    BEFORE INSERT ON task_beneficiaries
    BEGIN
      SELECT RAISE(ABORT, 'CROSS_ORG_BENEFICIARY')
      WHERE (SELECT organization_id FROM tasks WHERE id = NEW.task_id)
         != (SELECT organization_id FROM beneficiaries WHERE id = NEW.beneficiary_id);
    END
    ''',
    '''
    CREATE TRIGGER trg_task_beneficiaries_same_org_update
    BEFORE UPDATE ON task_beneficiaries
    BEGIN
      SELECT RAISE(ABORT, 'CROSS_ORG_BENEFICIARY')
      WHERE (SELECT organization_id FROM tasks WHERE id = NEW.task_id)
         != (SELECT organization_id FROM beneficiaries WHERE id = NEW.beneficiary_id);
    END
    ''',
    '''
    CREATE TRIGGER trg_task_employees_same_org_insert
    BEFORE INSERT ON task_employees
    BEGIN
      SELECT RAISE(ABORT, 'CROSS_ORG_EMPLOYEE')
      WHERE (SELECT organization_id FROM tasks WHERE id = NEW.task_id)
         != (SELECT organization_id FROM employees WHERE id = NEW.employee_id);
    END
    ''',
    '''
    CREATE TRIGGER trg_task_employees_same_org_update
    BEFORE UPDATE ON task_employees
    BEGIN
      SELECT RAISE(ABORT, 'CROSS_ORG_EMPLOYEE')
      WHERE (SELECT organization_id FROM tasks WHERE id = NEW.task_id)
         != (SELECT organization_id FROM employees WHERE id = NEW.employee_id);
    END
    ''',
    // منع نقل المهمة بين المؤسسات (R19 / D-69)
    '''
    CREATE TRIGGER trg_tasks_immutable_org
    BEFORE UPDATE OF organization_id ON tasks
    WHEN OLD.organization_id != NEW.organization_id
    BEGIN
      SELECT RAISE(ABORT, 'TASK_ORG_IMMUTABLE');
    END
    ''',
    // الفهارس المعتمدة في 04_ERD_DATABASE.md
    'CREATE INDEX idx_tasks_org_date_status ON tasks(organization_id, task_date, status)',
    'CREATE INDEX idx_tasks_org_completion ON tasks(organization_id, completion_date)',
    'CREATE INDEX idx_tasks_org_pinned ON tasks(organization_id, is_pinned)',
    'CREATE INDEX idx_tasks_category ON tasks(category_id)',
    'CREATE INDEX idx_tasks_project ON tasks(project_id)',
    'CREATE INDEX idx_reminders_status_scheduled ON reminders(status, scheduled_at_utc)',
    'CREATE INDEX idx_task_beneficiaries_beneficiary ON task_beneficiaries(beneficiary_id)',
    'CREATE INDEX idx_task_employees_employee ON task_employees(employee_id)',
    'CREATE INDEX idx_task_status_history_task_time ON task_status_history(task_id, event_at)',
    'CREATE INDEX idx_task_audit_logs_task_time ON task_audit_logs(task_id, event_at)',
    'CREATE INDEX idx_reminder_logs_reminder_time ON reminder_logs(reminder_id, event_at)',
    'CREATE INDEX idx_notification_outbox_pending ON notification_outbox(processed_at, created_at)',
  ];
}
