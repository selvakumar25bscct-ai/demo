import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/services/database_schema.dart';
import 'package:strayspark/services/sqlite_database_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'initializes all tables, indexes, and foreign-key enforcement',
    () async {
      final directory = await Directory.systemTemp.createTemp('strayspark-db-');
      final service = _serviceAt(directory);
      addTearDown(() async {
        await service.close();
        await directory.delete(recursive: true);
      });

      await service.initialize();
      expect(service.isInitialized, isTrue);
      final database = await service.database;
<<<<<<< HEAD
      expect(await database.getVersion(), 4);
=======
      expect(await database.getVersion(), 10);
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5

      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master "
        "WHERE type = 'table' AND name NOT LIKE 'sqlite_%'",
      );
      expect(
        tables.map((row) => row['name']),
        unorderedEquals([
          'users',
          'auth_user_links',
          'feeding_points',
          'feeding_point_approval_history',
          'feeding_schedules',
          'volunteer_assignments',
          'feeding_reports',
          'feeding_report_photos',
          'supply_inventory',
          'supply_stock_movements',
          'supply_requests',
          'supply_deliveries',
          'notifications',
          'activity_logs',
          'local_auth_profiles',
          'local_auth_sessions',
        ]),
      );

      final indexes = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'index'",
      );
      expect(
        indexes.map((row) => row['name']),
        containsAll([
          'idx_users_role_status',
          'idx_auth_user_links_email',
          'idx_feeding_points_auth_creator_status',
          'idx_feeding_points_name_address',
          'idx_feeding_point_approval_history_point_date',
          'idx_feeding_schedules_point_start',
          'idx_assignments_volunteer_status',
          'idx_feeding_report_photos_report',
          'idx_feeding_reports_verification_status',
          'idx_inventory_stock_level',
          'idx_stock_movements_item_date',
          'idx_supply_requests_status_date',
          'idx_supply_deliveries_date',
          'idx_notifications_user_unread',
          'idx_activity_logs_entity_date',
        ]),
      );
      expect(
        (await database.rawQuery('PRAGMA foreign_keys')).single['foreign_keys'],
        1,
      );
      expect(await database.rawQuery('PRAGMA foreign_key_check'), isEmpty);
    },
  );

  test('constraints and relationships protect application records', () async {
    final directory = await Directory.systemTemp.createTemp('strayspark-db-');
    final service = _serviceAt(directory);
    addTearDown(() async {
      await service.close();
      await directory.delete(recursive: true);
    });
    final database = await service.database;

    final administratorId = await _insertUser(
      database,
      email: 'admin@example.org',
      phone: '+15550000001',
      role: 'administrator',
    );
    final volunteerId = await _insertUser(
      database,
      email: 'volunteer@example.org',
      phone: '+15550000002',
      role: 'volunteer',
    );
    final feedingPointId = await database.insert('feeding_points', {
      'created_by_user_id': administratorId,
      'name': 'Maple Street',
      'address': '10 Maple Street',
      'latitude': 40.1,
      'longitude': -73.9,
    });
    final scheduleId = await database.insert('feeding_schedules', {
      'feeding_point_id': feedingPointId,
      'created_by_user_id': administratorId,
      'scheduled_start': '2026-12-24T17:00:00.000Z',
      'scheduled_end': '2026-12-24T18:00:00.000Z',
    });
    final assignmentId = await database.insert('volunteer_assignments', {
      'schedule_id': scheduleId,
      'volunteer_user_id': volunteerId,
      'assigned_by_user_id': administratorId,
    });
    final reportId = await database.insert('feeding_reports', {
      'assignment_id': assignmentId,
      'reported_by_user_id': volunteerId,
      'outcome': 'completed',
      'food_amount_grams': 750,
    });
    final inventoryId = await database.insert('supply_inventory', {
      'feeding_point_id': feedingPointId,
      'item_name': 'Dry food',
      'quantity': 8,
      'unit': 'bag',
      'low_stock_threshold': 2,
      'updated_by_user_id': administratorId,
    });
    final requestId = await database.insert('supply_requests', {
      'feeding_point_id': feedingPointId,
      'requested_by_user_id': volunteerId,
      'reviewed_by_user_id': administratorId,
      'item_name': 'Dry food',
      'quantity': 2,
      'unit': 'bag',
    });
    await database.insert('notifications', {
      'user_id': volunteerId,
      'category': 'supply_request',
      'title': 'Supply request updated',
      'body': 'Your request is ready for review.',
      'related_entity_type': 'supply_request',
      'related_entity_id': requestId,
    });
    await database.insert('activity_logs', {
      'actor_user_id': administratorId,
      'action': 'supply_request_reviewed',
      'entity_type': 'supply_request',
      'entity_id': requestId,
    });

    expect(reportId, greaterThan(0));
    expect(inventoryId, greaterThan(0));
    expect(
      (await database.query(
        'feeding_reports',
        where: 'assignment_id = ?',
        whereArgs: [assignmentId],
      )).single['outcome'],
      'completed',
    );
    expect(
      (await database.query(
        'supply_requests',
        where: 'id = ?',
        whereArgs: [requestId],
      )).single['status'],
      'pending',
    );

    final user = (await database.query(
      'users',
      where: 'id = ?',
      whereArgs: [volunteerId],
    )).single;
    expect(user['created_at'], isA<String>());
    expect(user['updated_at'], isA<String>());

    await expectLater(
      _insertUser(
        database,
        email: 'ADMIN@example.org',
        phone: '+15550000003',
        role: 'volunteer',
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      _insertUser(
        database,
        email: 'another@example.org',
        phone: '+15550000002',
        role: 'volunteer',
      ),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      database.insert('volunteer_assignments', {
        'schedule_id': scheduleId,
        'volunteer_user_id': volunteerId,
        'assigned_by_user_id': administratorId,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      database.insert('feeding_reports', {
        'assignment_id': assignmentId,
        'reported_by_user_id': volunteerId,
        'outcome': 'completed',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      database.insert('supply_inventory', {
        'feeding_point_id': feedingPointId,
        'item_name': 'Dry food',
        'quantity': 1,
        'unit': 'bag',
        'updated_by_user_id': administratorId,
      }),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      database.insert('supply_requests', {
        'feeding_point_id': feedingPointId,
        'requested_by_user_id': volunteerId,
        'item_name': 'Dry food',
        'quantity': 0,
        'unit': 'bag',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      database.insert('feeding_points', {
        'created_by_user_id': 999999,
        'name': 'Invalid point',
        'address': 'Nowhere',
      }),
      throwsA(isA<DatabaseException>()),
    );
    await expectLater(
      database.insert('feeding_schedules', {
        'feeding_point_id': feedingPointId,
        'created_by_user_id': administratorId,
        'scheduled_start': '2026-12-24T18:00:00.000Z',
        'scheduled_end': '2026-12-24T17:00:00.000Z',
      }),
      throwsA(isA<DatabaseException>()),
    );
  });

  test(
    'connection initialization is shared and data survives reopen',
    () async {
      final directory = await Directory.systemTemp.createTemp('strayspark-db-');
      final service = _serviceAt(directory);
      addTearDown(() async {
        await service.close();
        await directory.delete(recursive: true);
      });

      await Future.wait([
        service.initialize(),
        service.initialize(),
        service.database.then((_) {}),
      ]);
      expect(service.isInitialized, isTrue);
      final firstConnection = await service.database;
      final userId = await _insertUser(
        firstConnection,
        email: 'persistent@example.org',
        phone: '+15550000004',
        role: 'community_member',
      );

      await service.close();
      expect(service.isInitialized, isFalse);

      await service.initialize();
      final reopenedConnection = await service.database;
      expect(service.isInitialized, isTrue);
      expect(
        (await reopenedConnection.query(
          'users',
          where: 'id = ?',
          whereArgs: [userId],
        )).single['email'],
        'persistent@example.org',
      );

      final oldUpdatedAt = (await reopenedConnection.query(
        'users',
        columns: ['updated_at'],
        where: 'id = ?',
        whereArgs: [userId],
      )).single['updated_at'];
      await Future<void>.delayed(const Duration(milliseconds: 20));
      await reopenedConnection.update(
        'users',
        {'full_name': 'Updated Member'},
        where: 'id = ?',
        whereArgs: [userId],
      );
      final newUpdatedAt = (await reopenedConnection.query(
        'users',
        columns: ['updated_at'],
        where: 'id = ?',
        whereArgs: [userId],
      )).single['updated_at'];
      expect(newUpdatedAt, isNot(oldUpdatedAt));
    },
  );

  test('version 1 databases migrate without losing users', () async {
    final directory = await Directory.systemTemp.createTemp('strayspark-db-');
    final databasePath = path.join(directory.path, 'strayspark-test.db');
    final oldDatabase = await databaseFactoryFfi.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 1,
        onCreate: (database, _) async {
          await DatabaseSchema.create(database);
          await database.execute('DROP TABLE auth_user_links');
        },
      ),
    );
    final userId = await _insertUser(
      oldDatabase,
      email: 'legacy@example.org',
      phone: '+15550000006',
      role: 'volunteer',
    );
    await oldDatabase.close();

    final service = _serviceAt(directory);
    addTearDown(() async {
      await service.close();
      await directory.delete(recursive: true);
    });
    final upgraded = await service.database;

<<<<<<< HEAD
    expect(await upgraded.getVersion(), 4);
=======
    expect(await upgraded.getVersion(), 10);
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    expect(
      (await upgraded.query(
        'users',
        where: 'id = ?',
        whereArgs: [userId],
      )).single['email'],
      'legacy@example.org',
    );
    expect(
      await upgraded.query(
        'sqlite_master',
        where: 'type = ? AND name = ?',
        whereArgs: ['table', 'auth_user_links'],
      ),
      isNotEmpty,
    );
    expect(await upgraded.rawQuery('PRAGMA foreign_key_check'), isEmpty);
  });

  test('version 2 feeding points receive registration fields', () async {
    final directory = await Directory.systemTemp.createTemp('strayspark-db-');
    final databasePath = path.join(directory.path, 'strayspark-test.db');
    final oldDatabase = await databaseFactoryFfi.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (database, _) async {
          await database.execute('''
            CREATE TABLE feeding_points (
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              created_by_user_id INTEGER NOT NULL,
              name TEXT NOT NULL,
              address TEXT NOT NULL,
              description TEXT,
              latitude REAL,
              longitude REAL,
              status TEXT NOT NULL DEFAULT 'active',
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
          await database.insert('feeding_points', {
            'created_by_user_id': 7,
            'name': 'Legacy point',
            'address': '7 Old Road',
            'created_at': '2026-01-01T00:00:00.000Z',
            'updated_at': '2026-01-01T00:00:00.000Z',
          });
        },
      ),
    );
    await oldDatabase.close();

    final service = _serviceAt(directory);
    addTearDown(() async {
      await service.close();
      await directory.delete(recursive: true);
    });
    final upgraded = await service.database;
    final point = (await upgraded.query('feeding_points')).single;

<<<<<<< HEAD
    expect(await upgraded.getVersion(), 4);
=======
    expect(await upgraded.getVersion(), 10);
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    expect(point['name'], 'Legacy point');
    expect(point['animal_type'], 'Other');
    expect(point['last_fed_at'], isNull);
    expect(point['animal_count'], 0);
    expect(point['feeding_requirements'], 'Not recorded');
    expect(point['registration_status'], 'approved');
    expect(point['location_photo'], isNull);
  });

  test(
    'version 5 databases migrate feeding execution and verification',
    () async {
      final directory = await Directory.systemTemp.createTemp('strayspark-db-');
      final databasePath = path.join(directory.path, 'strayspark-test.db');
      final oldDatabase = await databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 5,
          onCreate: (database, _) async {
            await database.execute(
              'CREATE TABLE users (id INTEGER PRIMARY KEY)',
            );
            await database.execute(
              'CREATE TABLE feeding_points (id INTEGER PRIMARY KEY)',
            );
            await database.execute(
              'CREATE TABLE volunteer_assignments (id INTEGER PRIMARY KEY)',
            );
            await database.execute(
              'CREATE TABLE feeding_reports '
              '(id INTEGER PRIMARY KEY, reported_at TEXT)',
            );
            await database.insert('feeding_reports', {
              'id': 42,
              'reported_at': '2026-06-01T10:00:00.000Z',
            });
          },
        ),
      );
      await oldDatabase.close();

      final service = _serviceAt(directory);
      addTearDown(() async {
        await service.close();
        await directory.delete(recursive: true);
      });
      final upgraded = await service.database;

      expect(await upgraded.getVersion(), 10);
      expect(
        (await upgraded.rawQuery('PRAGMA table_info(feeding_points)'))
            .map((column) => column['name']),
        contains('last_fed_at'),
      );
      expect(
        (await upgraded.rawQuery('PRAGMA table_info(volunteer_assignments)'))
            .map((column) => column['name']),
        contains('started_at'),
      );
      expect(
        (await upgraded.rawQuery('PRAGMA table_info(feeding_reports)'))
            .map((column) => column['name']),
        containsAll([
          'started_at',
          'completed_at',
          'verification_status',
          'verification_note',
          'reviewed_by_user_id',
          'reviewed_at',
        ]),
      );
      expect(
        await upgraded.query(
          'sqlite_master',
          where: 'type = ? AND name = ?',
          whereArgs: ['table', 'feeding_report_photos'],
        ),
        isNotEmpty,
      );
      final migratedReport = (await upgraded.query(
        'feeding_reports',
        where: 'id = ?',
        whereArgs: [42],
      )).single;
      expect(migratedReport['verification_status'], 'pending');
      expect(migratedReport['reported_at'], '2026-06-01T10:00:00.000Z');
    },
  );

  test(
    'version 7 inventory receives categories, expiry, and movement history',
    () async {
      final directory = await Directory.systemTemp.createTemp('strayspark-db-');
      final databasePath = path.join(directory.path, 'strayspark-test.db');
      final oldDatabase = await databaseFactoryFfi.openDatabase(
        databasePath,
        options: OpenDatabaseOptions(
          version: 7,
          onCreate: (database, _) async {
            await database.execute(
              'CREATE TABLE users (id INTEGER PRIMARY KEY)',
            );
            await database.execute(
              'CREATE TABLE feeding_points (id INTEGER PRIMARY KEY)',
            );
            await database.execute('''
            CREATE TABLE supply_inventory (
              id INTEGER PRIMARY KEY,
              feeding_point_id INTEGER NOT NULL,
              item_name TEXT NOT NULL,
              quantity REAL NOT NULL,
              unit TEXT NOT NULL,
              low_stock_threshold REAL NOT NULL,
              updated_by_user_id INTEGER NOT NULL,
              created_at TEXT NOT NULL,
              updated_at TEXT NOT NULL
            )
          ''');
            await database.insert('supply_inventory', {
              'id': 12,
              'feeding_point_id': 3,
              'item_name': 'Legacy kibble',
              'quantity': 4,
              'unit': 'kg',
              'low_stock_threshold': 1,
              'updated_by_user_id': 2,
              'created_at': '2026-01-01T00:00:00.000Z',
              'updated_at': '2026-01-01T00:00:00.000Z',
            });
          },
        ),
      );
      await oldDatabase.close();

      final service = _serviceAt(directory);
      addTearDown(() async {
        await service.close();
        await directory.delete(recursive: true);
      });
      final upgraded = await service.database;
      final item = (await upgraded.query(
        'supply_inventory',
        where: 'id = ?',
        whereArgs: [12],
      )).single;

      expect(await upgraded.getVersion(), 10);
      expect(item['item_name'], 'Legacy kibble');
      expect(item['quantity'], 4);
      expect(item['category'], 'other');
      expect(item['expires_on'], isNull);
      expect(
        await upgraded.query(
          'sqlite_master',
          where: 'type = ? AND name = ?',
          whereArgs: ['table', 'supply_stock_movements'],
        ),
        isNotEmpty,
      );
    },
  );
}

SqliteDatabaseService _serviceAt(Directory directory) => SqliteDatabaseService(
  factory: databaseFactoryFfi,
  databasePath: path.join(directory.path, 'strayspark-test.db'),
);

Future<int> _insertUser(
  Database database, {
  required String email,
  required String phone,
  required String role,
}) {
  return database.insert('users', {
    'full_name': 'Test Member',
    'email': email,
    'phone_number': phone,
    'password_hash': 'test-only-password-hash',
    'role': role,
  });
}
