import 'package:sqflite/sqflite.dart';

/// Versioned SQLite schema for StraySpark's persistent application data.
abstract final class DatabaseSchema {
  static const int version = 4;

  static const String _timestampDefault =
      "(strftime('%Y-%m-%dT%H:%M:%fZ', 'now'))";

  static const List<String> _tables = [
    '''
    CREATE TABLE users (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      full_name TEXT NOT NULL CHECK (length(trim(full_name)) > 0),
      email TEXT NOT NULL COLLATE NOCASE UNIQUE
        CHECK (length(trim(email)) > 3 AND instr(email, '@') > 1),
      phone_number TEXT NOT NULL UNIQUE
        CHECK (length(trim(phone_number)) > 0),
      password_hash TEXT NOT NULL
        CHECK (length(trim(password_hash)) > 0),
      role TEXT NOT NULL CHECK (role IN (
        'administrator', 'volunteer', 'community_member',
        'feeding_point_coordinator', 'supporter'
      )),
      status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'suspended', 'deactivated')),
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault
    )
    ''',
    '''
    CREATE TABLE auth_user_links (
      auth_user_id TEXT PRIMARY KEY NOT NULL,
      local_user_id INTEGER UNIQUE,
      normalized_email TEXT NOT NULL COLLATE NOCASE,
      linked_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (local_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE SET NULL
    )
    ''',
    '''
    CREATE TABLE feeding_points (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      created_by_user_id INTEGER NOT NULL,
      created_by_auth_user_id TEXT,
      name TEXT NOT NULL CHECK (length(trim(name)) > 0),
      address TEXT NOT NULL CHECK (length(trim(address)) > 0),
      description TEXT,
      latitude REAL,
      longitude REAL,
      animal_type TEXT NOT NULL DEFAULT 'Other'
        CHECK (length(trim(animal_type)) > 0),
      animal_count INTEGER NOT NULL DEFAULT 0 CHECK (animal_count >= 0),
      feeding_requirements TEXT NOT NULL DEFAULT 'Not recorded'
        CHECK (length(trim(feeding_requirements)) > 0),
      location_photo BLOB,
      registration_status TEXT NOT NULL DEFAULT 'approved'
        CHECK (registration_status IN ('pending', 'approved', 'rejected')),
      rejection_reason TEXT,
      status TEXT NOT NULL DEFAULT 'active'
        CHECK (status IN ('active', 'inactive', 'needs_attention')),
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (created_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      CHECK (
        (latitude IS NULL AND longitude IS NULL) OR
        (latitude BETWEEN -90 AND 90 AND longitude BETWEEN -180 AND 180)
      )
    )
    ''',
    '''
    CREATE TABLE feeding_point_approval_history (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      feeding_point_id INTEGER NOT NULL,
      actor_user_id INTEGER NOT NULL,
      previous_registration_status TEXT
        CHECK (previous_registration_status IS NULL OR
          previous_registration_status IN ('pending', 'approved', 'rejected')),
      registration_status TEXT NOT NULL
        CHECK (registration_status IN ('pending', 'approved', 'rejected')),
      previous_status TEXT
        CHECK (previous_status IS NULL OR
          previous_status IN ('active', 'inactive', 'needs_attention')),
      status TEXT NOT NULL
        CHECK (status IN ('active', 'inactive', 'needs_attention')),
      rejection_reason TEXT,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (feeding_point_id) REFERENCES feeding_points(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (actor_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
    )
    ''',
    '''
    CREATE TABLE feeding_schedules (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      feeding_point_id INTEGER NOT NULL,
      created_by_user_id INTEGER NOT NULL,
      scheduled_start TEXT NOT NULL,
      scheduled_end TEXT NOT NULL,
      notes TEXT,
      status TEXT NOT NULL DEFAULT 'scheduled'
        CHECK (status IN ('scheduled', 'in_progress', 'completed', 'cancelled')),
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (feeding_point_id) REFERENCES feeding_points(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (created_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      CHECK (scheduled_start < scheduled_end)
    )
    ''',
    '''
    CREATE TABLE volunteer_assignments (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      schedule_id INTEGER NOT NULL,
      volunteer_user_id INTEGER NOT NULL,
      assigned_by_user_id INTEGER NOT NULL,
      status TEXT NOT NULL DEFAULT 'assigned'
        CHECK (status IN ('assigned', 'accepted', 'declined', 'completed', 'cancelled')),
      assigned_at TEXT NOT NULL DEFAULT $_timestampDefault,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (schedule_id) REFERENCES feeding_schedules(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (volunteer_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (assigned_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      UNIQUE (schedule_id, volunteer_user_id)
    )
    ''',
    '''
    CREATE TABLE feeding_reports (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      assignment_id INTEGER NOT NULL UNIQUE,
      reported_by_user_id INTEGER NOT NULL,
      outcome TEXT NOT NULL
        CHECK (outcome IN ('completed', 'partial', 'unable_to_complete')),
      notes TEXT,
      food_amount_grams REAL CHECK (food_amount_grams IS NULL OR food_amount_grams >= 0),
      photo_uri TEXT,
      reported_at TEXT NOT NULL DEFAULT $_timestampDefault,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (assignment_id) REFERENCES volunteer_assignments(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (reported_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT
    )
    ''',
    '''
    CREATE TABLE supply_inventory (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      feeding_point_id INTEGER NOT NULL,
      item_name TEXT NOT NULL CHECK (length(trim(item_name)) > 0),
      quantity REAL NOT NULL DEFAULT 0 CHECK (quantity >= 0),
      unit TEXT NOT NULL CHECK (length(trim(unit)) > 0),
      low_stock_threshold REAL NOT NULL DEFAULT 0
        CHECK (low_stock_threshold >= 0),
      updated_by_user_id INTEGER NOT NULL,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (feeding_point_id) REFERENCES feeding_points(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (updated_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      UNIQUE (feeding_point_id, item_name, unit)
    )
    ''',
    '''
    CREATE TABLE supply_requests (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      feeding_point_id INTEGER NOT NULL,
      requested_by_user_id INTEGER NOT NULL,
      reviewed_by_user_id INTEGER,
      item_name TEXT NOT NULL CHECK (length(trim(item_name)) > 0),
      quantity REAL NOT NULL CHECK (quantity > 0),
      unit TEXT NOT NULL CHECK (length(trim(unit)) > 0),
      status TEXT NOT NULL DEFAULT 'pending'
        CHECK (status IN ('pending', 'approved', 'rejected', 'fulfilled', 'cancelled')),
      notes TEXT,
      requested_at TEXT NOT NULL DEFAULT $_timestampDefault,
      resolved_at TEXT,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      updated_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (feeding_point_id) REFERENCES feeding_points(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (requested_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
      FOREIGN KEY (reviewed_by_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE SET NULL
    )
    ''',
    '''
    CREATE TABLE notifications (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      user_id INTEGER NOT NULL,
      category TEXT NOT NULL
        CHECK (category IN ('assignment', 'schedule', 'supply_request', 'feeding_report', 'general')),
      title TEXT NOT NULL CHECK (length(trim(title)) > 0),
      body TEXT NOT NULL CHECK (length(trim(body)) > 0),
      related_entity_type TEXT,
      related_entity_id INTEGER,
      read_at TEXT,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE CASCADE,
      CHECK (
        (related_entity_type IS NULL AND related_entity_id IS NULL) OR
        (related_entity_type IS NOT NULL AND related_entity_id IS NOT NULL
          AND related_entity_id > 0)
      )
    )
    ''',
    '''
    CREATE TABLE activity_logs (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      actor_user_id INTEGER,
      action TEXT NOT NULL CHECK (length(trim(action)) > 0),
      entity_type TEXT NOT NULL
        CHECK (entity_type IN (
          'system', 'user', 'feeding_point', 'feeding_schedule',
          'volunteer_assignment', 'feeding_report', 'supply_inventory',
          'supply_request', 'notification'
        )),
      entity_id INTEGER,
      details TEXT,
      created_at TEXT NOT NULL DEFAULT $_timestampDefault,
      FOREIGN KEY (actor_user_id) REFERENCES users(id)
        ON UPDATE CASCADE ON DELETE SET NULL,
      CHECK (
        (entity_type = 'system' AND entity_id IS NULL) OR
        (entity_type != 'system' AND entity_id IS NOT NULL AND entity_id > 0)
      )
    )
    ''',
  ];

  static const List<String> _indexes = [
    'CREATE INDEX idx_users_role_status ON users(role, status)',
    'CREATE INDEX idx_auth_user_links_email '
        'ON auth_user_links(normalized_email)',
    'CREATE INDEX idx_feeding_points_creator_status '
        'ON feeding_points(created_by_user_id, status)',
    'CREATE INDEX idx_feeding_points_coordinates '
        'ON feeding_points(latitude, longitude)',
    'CREATE INDEX idx_feeding_points_auth_creator_status '
        'ON feeding_points(created_by_auth_user_id, registration_status)',
    'CREATE INDEX idx_feeding_points_name_address '
        'ON feeding_points(lower(trim(name)), lower(trim(address)))',
    'CREATE INDEX idx_feeding_point_approval_history_point_date '
        'ON feeding_point_approval_history(feeding_point_id, created_at)',
    'CREATE INDEX idx_feeding_schedules_point_start '
        'ON feeding_schedules(feeding_point_id, scheduled_start)',
    'CREATE INDEX idx_feeding_schedules_status_start '
        'ON feeding_schedules(status, scheduled_start)',
    'CREATE INDEX idx_feeding_schedules_creator '
        'ON feeding_schedules(created_by_user_id)',
    'CREATE INDEX idx_assignments_volunteer_status '
        'ON volunteer_assignments(volunteer_user_id, status)',
    'CREATE INDEX idx_assignments_assigner '
        'ON volunteer_assignments(assigned_by_user_id)',
    'CREATE INDEX idx_feeding_reports_reporter_date '
        'ON feeding_reports(reported_by_user_id, reported_at)',
    'CREATE INDEX idx_inventory_updater '
        'ON supply_inventory(updated_by_user_id)',
    'CREATE INDEX idx_supply_requests_status_date '
        'ON supply_requests(status, requested_at)',
    'CREATE INDEX idx_supply_requests_point '
        'ON supply_requests(feeding_point_id)',
    'CREATE INDEX idx_supply_requests_requester_date '
        'ON supply_requests(requested_by_user_id, requested_at)',
    'CREATE INDEX idx_supply_requests_reviewer '
        'ON supply_requests(reviewed_by_user_id)',
    'CREATE INDEX idx_notifications_user_unread '
        'ON notifications(user_id, read_at, created_at)',
    'CREATE INDEX idx_notifications_entity '
        'ON notifications(related_entity_type, related_entity_id)',
    'CREATE INDEX idx_activity_logs_entity_date '
        'ON activity_logs(entity_type, entity_id, created_at)',
    'CREATE INDEX idx_activity_logs_actor_date '
        'ON activity_logs(actor_user_id, created_at)',
  ];

  static const List<String> _timestampTables = [
    'users',
    'feeding_points',
    'feeding_schedules',
    'volunteer_assignments',
    'feeding_reports',
    'supply_inventory',
    'supply_requests',
  ];

  static Future<void> create(DatabaseExecutor database) async {
    for (final statement in _tables) {
      await database.execute(statement);
    }
    for (final statement in _indexes) {
      await database.execute(statement);
    }
    for (final table in _timestampTables) {
      await database.execute('''
        CREATE TRIGGER ${table}_updated_at
        AFTER UPDATE ON $table
        FOR EACH ROW
        WHEN NEW.updated_at = OLD.updated_at
        BEGIN
          UPDATE $table
          SET updated_at = strftime('%Y-%m-%dT%H:%M:%fZ', 'now')
          WHERE id = NEW.id;
        END
      ''');
    }
    await createScheduleApprovalTriggers(database);
  }

  static Future<void> createScheduleApprovalTriggers(
    DatabaseExecutor database,
  ) async {
    final schedulesTable = await database.rawQuery(
      "SELECT name FROM sqlite_master "
      "WHERE type = 'table' AND name = 'feeding_schedules'",
    );
    if (schedulesTable.isEmpty) return;
    await database.execute('''
      CREATE TRIGGER IF NOT EXISTS feeding_schedules_require_approved_point
      BEFORE INSERT ON feeding_schedules
      FOR EACH ROW
      WHEN COALESCE((
        SELECT registration_status = 'approved' AND status = 'active'
        FROM feeding_points WHERE id = NEW.feeding_point_id
      ), 0) = 0
      BEGIN
        SELECT RAISE(ABORT,
          'Feeding point must be approved and active before scheduling.');
      END
    ''');
    await database.execute('''
      CREATE TRIGGER IF NOT EXISTS feeding_schedules_update_require_approved_point
      BEFORE UPDATE ON feeding_schedules
      FOR EACH ROW
      WHEN COALESCE((
        SELECT registration_status = 'approved' AND status = 'active'
        FROM feeding_points WHERE id = NEW.feeding_point_id
      ), 0) = 0
      BEGIN
        SELECT RAISE(ABORT,
          'Feeding point must be approved and active before scheduling.');
      END
    ''');
  }

  static Future<void> migrateFeedingPointApprovals(Database database) async {
    final columns = await database.rawQuery(
      'PRAGMA table_info(feeding_points)',
    );
    if (!columns.any((column) => column['name'] == 'rejection_reason')) {
      await database.execute(
        'ALTER TABLE feeding_points ADD COLUMN rejection_reason TEXT',
      );
    }

    await database.execute('''
      CREATE TABLE IF NOT EXISTS feeding_point_approval_history (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        feeding_point_id INTEGER NOT NULL,
        actor_user_id INTEGER NOT NULL,
        previous_registration_status TEXT
          CHECK (previous_registration_status IS NULL OR
            previous_registration_status IN ('pending', 'approved', 'rejected')),
        registration_status TEXT NOT NULL
          CHECK (registration_status IN ('pending', 'approved', 'rejected')),
        previous_status TEXT
          CHECK (previous_status IS NULL OR
            previous_status IN ('active', 'inactive', 'needs_attention')),
        status TEXT NOT NULL
          CHECK (status IN ('active', 'inactive', 'needs_attention')),
        rejection_reason TEXT,
        created_at TEXT NOT NULL DEFAULT $_timestampDefault,
        FOREIGN KEY (feeding_point_id) REFERENCES feeding_points(id)
          ON UPDATE CASCADE ON DELETE RESTRICT,
        FOREIGN KEY (actor_user_id) REFERENCES users(id)
          ON UPDATE CASCADE ON DELETE RESTRICT
      )
    ''');
    await database.execute(
      'CREATE INDEX IF NOT EXISTS '
      'idx_feeding_point_approval_history_point_date '
      'ON feeding_point_approval_history(feeding_point_id, created_at)',
    );
    await database.execute(
      "UPDATE feeding_points SET status = 'inactive' "
      "WHERE registration_status != 'approved'",
    );
    await createScheduleApprovalTriggers(database);
  }

  static Future<void> createAuthUserLinks(DatabaseExecutor database) async {
    await database.execute('''
        CREATE TABLE IF NOT EXISTS auth_user_links (
          auth_user_id TEXT PRIMARY KEY NOT NULL,
          local_user_id INTEGER UNIQUE,
          normalized_email TEXT NOT NULL COLLATE NOCASE,
          linked_at TEXT NOT NULL DEFAULT $_timestampDefault,
          FOREIGN KEY (local_user_id) REFERENCES users(id)
            ON UPDATE CASCADE ON DELETE SET NULL
        )
    ''');
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_auth_user_links_email '
      'ON auth_user_links(normalized_email)',
    );
  }

  static Future<void> migrateFeedingPoints(Database database) async {
    const columns = <String, String>{
      'created_by_auth_user_id': 'TEXT',
      'animal_type':
          "TEXT NOT NULL DEFAULT 'Other' "
          "CHECK (length(trim(animal_type)) > 0)",
      'animal_count': 'INTEGER NOT NULL DEFAULT 0 CHECK (animal_count >= 0)',
      'feeding_requirements':
          "TEXT NOT NULL DEFAULT 'Not recorded' "
          "CHECK (length(trim(feeding_requirements)) > 0)",
      'location_photo': 'BLOB',
      'registration_status':
          "TEXT NOT NULL DEFAULT 'approved' "
          "CHECK (registration_status IN ('pending', 'approved', 'rejected'))",
    };
    final existingColumns = await database.rawQuery(
      'PRAGMA table_info(feeding_points)',
    );
    final existingNames = existingColumns
        .map((column) => column['name']! as String)
        .toSet();

    for (final entry in columns.entries) {
      if (existingNames.contains(entry.key)) continue;
      await database.execute(
        'ALTER TABLE feeding_points ADD COLUMN ${entry.key} ${entry.value}',
      );
    }

    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_feeding_points_auth_creator_status '
      'ON feeding_points(created_by_auth_user_id, registration_status)',
    );
    await database.execute(
      'CREATE INDEX IF NOT EXISTS idx_feeding_points_name_address '
      'ON feeding_points(lower(trim(name)), lower(trim(address)))',
    );
  }
}
