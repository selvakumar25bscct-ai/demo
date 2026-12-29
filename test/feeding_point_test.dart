import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'stores submitted details and photo and reloads the approval status',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-feeding-point-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });
      final repository = FeedingPointRepository(
        service: FeedingPointService(databaseService: databaseService),
      );
      final user = _user('member-1', 'member@example.org');
      final photo = Uint8List.fromList([1, 2, 3, 4]);

      final result = await repository.createForUser(
        user,
        FeedingPointModel(
          name: 'Maple Street',
          address: '10 Maple Street',
          latitude: 40.1,
          longitude: -73.9,
          animalType: 'Cats',
          animalCount: 6,
          feedingRequirements: 'Wet food and fresh water',
          description: 'Behind the community garden',
          locationPhoto: photo,
        ),
      );

      final created = result.valueOrNull!;
      expect(created.createdByAuthUserId, user.id);
      expect(created.registrationStatus, 'pending');
      expect(created.animalType, 'Cats');
      expect(created.animalCount, 6);
      expect(created.feedingRequirements, 'Wet food and fresh water');
      expect(created.locationPhoto, photo);

      final loaded = await repository.getForUser(user);
      expect(loaded.valueOrNull, hasLength(1));
      expect(loaded.valueOrNull!.single.locationPhoto, photo);
      expect(loaded.valueOrNull!.single.latitude, 40.1);
      expect(loaded.valueOrNull!.single.registrationStatus, 'pending');
    },
  );

  test(
    'prevents duplicate locations and only permits owners to edit',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-feeding-point-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });
      final repository = FeedingPointRepository(
        service: FeedingPointService(databaseService: databaseService),
      );
      final owner = _user('member-1', 'member@example.org');
      final original = (await repository.createForUser(
        owner,
        _point(name: 'Maple Street', address: '10 Maple Street'),
      )).valueOrNull!;

      final duplicate = await repository.createForUser(
        _user('member-2', 'other@example.org'),
        _point(name: ' maple street ', address: '10 MAPLE STREET '),
      );
      expect(duplicate.errorOrNull, isA<ValidationException>());

      final edited = original.withCreator(
        userId: original.createdByUserId,
        authUserId: owner.id,
      );
      final unauthorized = await repository.updateForUser(
        _user('member-2', 'other@example.org'),
        edited,
      );
      expect(unauthorized.errorOrNull, isA<AuthorizationException>());

      final updated = await repository.updateForUser(
        owner,
        FeedingPointModel(
          id: original.id,
          createdByUserId: original.createdByUserId,
          createdByAuthUserId: original.createdByAuthUserId,
          name: original.name,
          address: original.address,
          animalType: original.animalType,
          animalCount: original.animalCount,
          feedingRequirements: 'Dry food',
        ),
      );
      expect(updated.valueOrNull?.registrationStatus, 'pending');
      expect(updated.valueOrNull?.feedingRequirements, 'Dry food');
    },
  );

<<<<<<< HEAD
  test('administrator decisions persist reasons, history, status, and schedule access', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-feeding-point-approval-',
=======
  test('loads only approved active feeding points with coordinates', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-approved-map-',
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
    );
    final databaseService = _databaseAt(directory);
    addTearDown(() async {
      await databaseService.close();
      await directory.delete(recursive: true);
    });
    final repository = FeedingPointRepository(
      service: FeedingPointService(databaseService: databaseService),
    );
<<<<<<< HEAD
    final owner = _user('member-1', 'member@example.org');
    final administrator = AuthUser(
      id: 'admin-1',
      fullName: 'Test Administrator',
      email: 'admin@example.org',
      phoneNumber: '+15550000003',
      role: DashboardRole.administrator,
      status: 'active',
    );
    final point = (await repository.createForUser(
      owner,
      _point(name: 'Review point', address: '10 Review Road'),
    )).valueOrNull!;

    expect(point.registrationStatus, 'pending');
    expect(point.status, 'inactive');
    expect(
      (await repository.getForAdministrator(owner)).errorOrNull,
      isA<AuthorizationException>(),
    );
    expect(
      (await repository.reviewForAdministrator(
        administrator,
        point.id,
        registrationStatus: 'rejected',
      )).errorOrNull,
      isA<ValidationException>(),
    );

    final database = await databaseService.database;
    final blockedSchedule = database.insert('feeding_schedules', {
      'feeding_point_id': int.parse(point.id),
      'created_by_user_id': int.parse(point.createdByUserId),
      'scheduled_start': '2027-01-01T17:00:00.000Z',
      'scheduled_end': '2027-01-01T18:00:00.000Z',
    });
    await expectLater(blockedSchedule, throwsException);

    final approved = (await repository.reviewForAdministrator(
      administrator,
      point.id,
      registrationStatus: 'approved',
    )).valueOrNull!;
    expect(approved.registrationStatus, 'approved');
    expect(approved.status, 'active');

    final approvedScheduleId = await database.insert('feeding_schedules', {
      'feeding_point_id': int.parse(point.id),
      'created_by_user_id': int.parse(point.createdByUserId),
      'scheduled_start': '2027-01-02T17:00:00.000Z',
      'scheduled_end': '2027-01-02T18:00:00.000Z',
    });

    final inactive = (await repository.updateStatusForAdministrator(
      administrator,
      point.id,
      status: 'inactive',
    )).valueOrNull!;
    expect(inactive.status, 'inactive');
    await expectLater(
      database.insert('feeding_schedules', {
        'feeding_point_id': int.parse(point.id),
        'created_by_user_id': int.parse(point.createdByUserId),
        'scheduled_start': '2027-01-03T17:00:00.000Z',
        'scheduled_end': '2027-01-03T18:00:00.000Z',
      }),
      throwsException,
    );
    await expectLater(
      database.update(
        'feeding_schedules',
        {'notes': 'Reschedule this visit'},
        where: 'id = ?',
        whereArgs: [approvedScheduleId],
      ),
      throwsException,
    );

    final history = (await repository.getApprovalHistory(
      administrator,
      point.id,
    )).valueOrNull!;
    expect(history, hasLength(3));
    expect(history.first.previousStatus, 'active');
    expect(history.first.status, 'inactive');
    expect(history[1].registrationStatus, 'approved');
    expect(history.last.actorName, owner.fullName);
    expect(history.first.actorName, administrator.fullName);
    expect(history[1].actorName, administrator.fullName);
  });

  test(
    'rejection requires and persists a reason in the location record',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-feeding-point-rejection-',
      );
      final databaseService = _databaseAt(directory);
      addTearDown(() async {
        await databaseService.close();
        await directory.delete(recursive: true);
      });
      final repository = FeedingPointRepository(
        service: FeedingPointService(databaseService: databaseService),
      );
      final owner = _user('member-1', 'member@example.org');
      final administrator = AuthUser(
        id: 'admin-1',
        fullName: 'Test Administrator',
        email: 'admin@example.org',
        phoneNumber: '+15550000003',
        role: DashboardRole.administrator,
        status: 'active',
      );
      final point = (await repository.createForUser(
        owner,
        _point(name: 'Rejected point', address: '20 Review Road'),
      )).valueOrNull!;

      final rejected = (await repository.reviewForAdministrator(
        administrator,
        point.id,
        registrationStatus: 'rejected',
        rejectionReason: 'Please provide a safe access point.',
      )).valueOrNull!;
      expect(rejected.registrationStatus, 'rejected');
      expect(rejected.status, 'inactive');
      expect(rejected.rejectionReason, 'Please provide a safe access point.');
      final history = (await repository.getApprovalHistory(
        administrator,
        point.id,
      )).valueOrNull!;
      expect(history.first.rejectionReason, rejected.rejectionReason);
    },
  );

=======
    final user = _user('member-1', 'member@example.org');

    await repository.createForUser(
      user,
      FeedingPointModel(
        name: 'Pending Point',
        address: '1 Pending Road',
        latitude: 40.1,
        longitude: -73.9,
      ),
    );

    final database = await databaseService.database;
    await database.rawInsert(
      '''
      INSERT INTO feeding_points
        (created_by_user_id, name, address, latitude, longitude,
         animal_type, animal_count, feeding_requirements,
         registration_status, status)
      VALUES (?, ?, ?, ?, ?, ?, ?, ?, 'approved', 'active')
      ''',
      [
        1,
        'Real Approved Point',
        '2 Approved Road',
        40.2,
        -73.8,
        'Cats',
        4,
        'Water',
      ],
    );

    final approved = await repository.getApproved();
    expect(approved.valueOrNull, hasLength(1));
    expect(approved.valueOrNull!.single.name, 'Real Approved Point');
  });

>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
  test('validates required details and GPS coordinate pairs', () {
    expect(
      const FeedingPointModel(
        createdByUserId: '1',
        name: ' ',
        address: 'Address',
      ).validate(),
      'Feeding point name is required.',
    );
    expect(
      const FeedingPointModel(
        createdByAuthUserId: 'member-1',
        name: 'Maple Street',
        address: '10 Maple Street',
        latitude: 40,
      ).validate(),
      'Latitude and longitude must both be provided.',
    );
    expect(
      const FeedingPointModel(
        createdByAuthUserId: 'member-1',
        name: 'Maple Street',
        address: '10 Maple Street',
        feedingRequirements: ' ',
      ).validate(),
      'Feeding requirements are required.',
    );
  });
}

AuthUser _user(String id, String email) => AuthUser(
  id: id,
  fullName: 'Test Member',
  email: email,
  phoneNumber: id == 'member-1' ? '+15550000001' : '+15550000002',
  role: DashboardRole.communityMember,
  status: 'active',
);

FeedingPointModel _point({required String name, required String address}) =>
    FeedingPointModel(
      name: name,
      address: address,
      animalType: 'Dogs',
      animalCount: 3,
      feedingRequirements: 'Dry food',
    );

SqliteDatabaseService _databaseAt(Directory directory) => SqliteDatabaseService(
  factory: databaseFactoryFfi,
  databasePath: path.join(directory.path, 'strayspark-test.db'),
);
