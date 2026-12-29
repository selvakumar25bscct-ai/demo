import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/activity_log_model.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/models/feeding_report_model.dart';
import 'package:strayspark/models/feeding_schedule_model.dart';
import 'package:strayspark/models/notification_model.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/models/supply_request_model.dart';
import 'package:strayspark/models/user_model.dart';
import 'package:strayspark/models/volunteer_assignment_model.dart';
import 'package:strayspark/repositories/activity_log_repository.dart';
import 'package:strayspark/repositories/assignment_repository.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/repositories/feeding_report_repository.dart';
import 'package:strayspark/repositories/notification_repository.dart';
import 'package:strayspark/repositories/schedule_repository.dart';
import 'package:strayspark/repositories/supply_repository.dart';
import 'package:strayspark/repositories/user_repository.dart';
import 'package:strayspark/services/activity_log_service.dart';
import 'package:strayspark/services/assignment_service.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/feeding_report_service.dart';
import 'package:strayspark/services/notification_service.dart';
import 'package:strayspark/services/schedule_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/supply_service.dart';
import 'package:strayspark/services/user_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test('repositories persist each domain entity with generated IDs', () async {
    final directory = await Directory.systemTemp.createTemp('strayspark-repo-');
    final databaseService = _databaseAt(directory);
    addTearDown(() async {
      await databaseService.close();
      await directory.delete(recursive: true);
    });

    final adminRepository = UserRepository(
      service: UserService(databaseService: databaseService),
    );
    final volunteerRepository = UserRepository(
      service: UserService(databaseService: databaseService),
    );
    final admin = (await adminRepository.create(
      _user('admin@example.org', '+15550000001', 'administrator'),
    )).valueOrNull!;
    final volunteer = (await volunteerRepository.create(
      _user('volunteer@example.org', '+15550000002', 'volunteer'),
    )).valueOrNull!;
    expect(int.parse(admin.id), greaterThan(0));
    expect(admin.toJson(), isNot(contains('password_hash')));

    final feedingPointRepository = FeedingPointRepository(
      service: FeedingPointService(databaseService: databaseService),
    );
    final feedingPoint = (await feedingPointRepository.create(
      FeedingPointModel(
        createdByUserId: admin.id,
        name: 'Maple Street',
        address: '10 Maple Street',
        registrationStatus: 'approved',
        latitude: 40.1,
        longitude: -73.9,
        registrationStatus: 'approved',
        status: 'active',
      ),
    )).valueOrNull!;

    final scheduleRepository = ScheduleRepository(
      service: ScheduleService(databaseService: databaseService),
    );
    final schedule = (await scheduleRepository.create(
      FeedingScheduleModel(
        feedingPointId: feedingPoint.id,
        createdByUserId: admin.id,
        scheduledStart: DateTime.utc(2027, 1, 1, 17),
        scheduledEnd: DateTime.utc(2027, 1, 1, 18),
      ),
    )).valueOrNull!;

    final assignmentRepository = AssignmentRepository(
      service: AssignmentService(databaseService: databaseService),
    );
    final assignment = (await assignmentRepository.create(
      VolunteerAssignmentModel(
        scheduleId: schedule.id,
        volunteerUserId: volunteer.id,
        assignedByUserId: admin.id,
      ),
    )).valueOrNull!;

    final reportRepository = FeedingReportRepository(
      service: FeedingReportService(databaseService: databaseService),
    );
    final report = (await reportRepository.create(
      FeedingReportModel(
        assignmentId: assignment.id,
        reportedByUserId: volunteer.id,
        outcome: 'completed',
        foodAmountGrams: 650,
      ),
    )).valueOrNull!;
    expect(report.foodAmountGrams, 650);

    final supplyRepository = SupplyRepository(
      service: SupplyService(databaseService: databaseService),
    );
    final inventory = (await supplyRepository.inventory.create(
      SupplyInventoryModel(
        feedingPointId: feedingPoint.id,
        itemName: 'Dry food',
        category: 'dry_food',
        quantity: 5,
        unit: 'bag',
        lowStockThreshold: 1,
        updatedByUserId: admin.id,
      ),
    )).valueOrNull!;
    final request = (await supplyRepository.requests.create(
      SupplyRequestModel(
        feedingPointId: feedingPoint.id,
        requestedByUserId: volunteer.id,
        itemName: 'Wet food',
        quantity: 4,
        unit: 'can',
      ),
    )).valueOrNull!;
    expect(inventory.quantity, 5);
    expect(request.status, 'pending');

    final notificationRepository = NotificationRepository(
      service: NotificationService(databaseService: databaseService),
    );
    final notification = (await notificationRepository.create(
      NotificationModel(
        userId: volunteer.id,
        category: 'assignment',
        title: 'New duty',
        body: 'A feeding duty was assigned to you.',
        relatedEntityType: 'volunteer_assignment',
        relatedEntityId: assignment.id,
      ),
    )).valueOrNull!;
    expect(notification.relatedEntityId, assignment.id);

    final activityRepository = ActivityLogRepository(
      service: ActivityLogService(databaseService: databaseService),
    );
    final activity = (await activityRepository.create(
      ActivityLogModel(
        actorUserId: admin.id,
        action: 'feeding_point_created',
        entityType: 'feeding_point',
        entityId: feedingPoint.id,
      ),
    )).valueOrNull!;
    expect(activity.entityId, feedingPoint.id);

    final fetchedSchedule = (await scheduleRepository.getById(schedule.id))
        .valueOrNull;
    expect(fetchedSchedule?.scheduledStart, DateTime.utc(2027, 1, 1, 17));
    expect((await activityRepository.getAll()).valueOrNull, hasLength(2));
  });

  test(
    'updates preserve creation time and delete reports missing IDs',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-repo-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });

      final users = UserRepository(
        service: UserService(databaseService: databaseService),
      );
      final created = (await users.create(
        _user('member@example.org', '+15550000003', 'community_member'),
      )).valueOrNull!;
      final edited = UserModel(
        id: created.id,
        fullName: 'Updated Member',
        email: created.email,
        phoneNumber: created.phoneNumber,
        passwordHash: created.passwordHash,
        role: created.role,
        status: created.status,
      );

      final updated = (await users.update(edited)).valueOrNull!;
      expect(updated.fullName, 'Updated Member');
      expect(updated.createdAt, created.createdAt);
      expect(updated.updatedAt, isNot(created.updatedAt));

      final deleted = await users.delete(created.id);
      expect(deleted.isSuccess, isTrue);
      final missing = await users.getById(created.id);
      expect(missing.errorOrNull, isA<NotFoundException>());
    },
  );

  test(
    'validation and SQLite constraint failures become Result errors',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-repo-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });
      final users = UserRepository(
        service: UserService(databaseService: databaseService),
      );

      final invalid = await users.create(
        _user('bad-email', '123', 'volunteer'),
      );
      expect(invalid.errorOrNull, isA<ValidationException>());

      final first = await users.create(
        _user('unique@example.org', '+15550000004', 'volunteer'),
      );
      expect(first.isSuccess, isTrue);
      final duplicate = await users.create(
        _user('UNIQUE@example.org', '+15550000005', 'volunteer'),
      );
      expect(duplicate.errorOrNull, isA<StorageException>());

      final points = FeedingPointRepository(
        service: FeedingPointService(databaseService: databaseService),
      );
      final invalidReference = await points.create(
        const FeedingPointModel(
          createdByUserId: '999999',
          name: 'Orphan point',
          address: 'No user',
        ),
      );
      expect(invalidReference.errorOrNull, isA<StorageException>());

      final invalidCoordinates = await points.create(
        FeedingPointModel(
          createdByUserId: first.valueOrNull!.id,
          name: 'Invalid coordinates',
          address: 'Test',
          latitude: double.nan,
          longitude: 0,
        ),
      );
      expect(invalidCoordinates.errorOrNull, isA<ValidationException>());
    },
  );
}

UserModel _user(String email, String phone, String role) => UserModel(
  fullName: 'Test User',
  email: email,
  phoneNumber: phone,
  passwordHash: 'test-only-password-hash',
  role: role,
);

SqliteDatabaseService _databaseAt(Directory directory) => SqliteDatabaseService(
  factory: databaseFactoryFfi,
  databasePath: path.join(directory.path, 'strayspark-test.db'),
);
