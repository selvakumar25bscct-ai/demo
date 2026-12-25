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

  test('loads only approved active feeding points with coordinates', () async {
    final directory = await Directory.systemTemp.createTemp(
      'strayspark-approved-map-',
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
