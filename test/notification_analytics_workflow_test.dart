import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/analytics_model.dart';
import 'package:strayspark/models/auth_session.dart';
import 'package:strayspark/models/dashboard_role.dart';
import 'package:strayspark/models/feeding_completion_model.dart';
import 'package:strayspark/models/feeding_point_model.dart';
import 'package:strayspark/models/supply_inventory_model.dart';
import 'package:strayspark/repositories/analytics_repository.dart';
import 'package:strayspark/repositories/feeding_point_repository.dart';
import 'package:strayspark/repositories/notification_repository.dart';
import 'package:strayspark/repositories/schedule_repository.dart';
import 'package:strayspark/repositories/supply_repository.dart';
import 'package:strayspark/repositories/volunteer_management_repository.dart';
import 'package:strayspark/services/analytics_service.dart';
import 'package:strayspark/services/feeding_point_service.dart';
import 'package:strayspark/services/notification_service.dart';
import 'package:strayspark/services/schedule_service.dart';
import 'package:strayspark/services/sqlite_database_service.dart';
import 'package:strayspark/services/supply_service.dart';
import 'package:strayspark/services/volunteer_management_service.dart';

void main() {
  setUpAll(sqfliteFfiInit);

  test(
    'complete StraySpark workflow integrates points, schedules, reports, supply, notifications, and analytics',
    () async {
      final directory = await Directory.systemTemp.createTemp(
        'strayspark-workflow-',
      );
      final dbService = SqliteDatabaseService(
        factory: databaseFactoryFfi,
        databasePath: path.join(directory.path, 'workflow.db'),
      );
      addTearDown(() async {
        await dbService.close();
        await directory.delete(recursive: true);
      });

      final db = await dbService.database;
      final adminDbId = await db.insert('users', {
        'full_name': 'Admin Lead',
        'email': 'admin@wf.test',
        'phone_number': '+15550002001',
        'password_hash': 'h1',
        'role': 'administrator',
        'status': 'active',
      });
      final volunteerDbId = await db.insert('users', {
        'full_name': 'Nina Volunteer',
        'email': 'nina@wf.test',
        'phone_number': '+15550002002',
        'password_hash': 'h2',
        'role': 'volunteer',
        'status': 'active',
      });
      await db.insert('users', {
        'full_name': 'Chris Member',
        'email': 'chris@wf.test',
        'phone_number': '+15550002003',
        'password_hash': 'h3',
        'role': 'community_member',
        'status': 'active',
      });

      const admin = AuthUser(
        id: 'wf-admin',
        fullName: 'Admin Lead',
        email: 'admin@wf.test',
        phoneNumber: '+15550002001',
        role: DashboardRole.administrator,
        status: 'active',
      );
      const volunteer = AuthUser(
        id: 'wf-vol',
        fullName: 'Nina Volunteer',
        email: 'nina@wf.test',
        phoneNumber: '+15550002002',
        role: DashboardRole.volunteer,
        status: 'active',
      );
      const member = AuthUser(
        id: 'wf-mem',
        fullName: 'Chris Member',
        email: 'chris@wf.test',
        phoneNumber: '+15550002003',
        role: DashboardRole.communityMember,
        status: 'active',
      );

      final pointRepo = FeedingPointRepository(
        service: FeedingPointService(databaseService: dbService),
      );
      final scheduleRepo = ScheduleRepository(
        service: ScheduleService(databaseService: dbService),
      );
      final volunteerRepo = VolunteerManagementRepository(
        service: VolunteerManagementService(databaseService: dbService),
      );
      final supplyRepo = SupplyRepository(
        service: SupplyService(databaseService: dbService),
      );
      final notifRepo = NotificationRepository(
        service: NotificationService(databaseService: dbService),
      );
      final analyticsRepo = AnalyticsRepository(
        service: AnalyticsService(databaseService: dbService),
      );

      // Empty dataset analytics must succeed with zero values and 0% coverage.
      final emptyStats = (await analyticsRepo.getAdminAnalytics(
        admin: admin,
        period: AnalyticsPeriod.weekly,
      )).valueOrNull!;
      expect(emptyStats.totalApprovedFeedingPoints, 0);
      expect(emptyStats.feedingLocationCoveragePercent, 0);
      expect(emptyStats.totalSupplyRequests, 0);

      // Non-admin blocked from analytics.
      final blockedAnalytics = await analyticsRepo.getAdminAnalytics(
        admin: volunteer,
      );
      expect(blockedAnalytics.errorOrNull, isA<AuthorizationException>());

      // 1. Community member registers a feeding point.
      final createdPoint = (await pointRepo.createForUser(
        member,
        const FeedingPointModel(
          name: 'Oak Park Gate',
          address: '45 Oak Park Ave',
          animalType: 'Dogs',
          animalCount: 8,
          feedingRequirements: 'Dry kibble twice daily',
          latitude: 12.9716,
          longitude: 77.5946,
        ),
      )).valueOrNull!;
      expect(createdPoint.registrationStatus, 'pending');

      // Not yet on approved map.
      expect((await pointRepo.getApproved()).valueOrNull!, isEmpty);

      // Non-admin cannot approve.
      expect(
        (await pointRepo.reviewFeedingPoint(
          admin: member,
          feedingPointId: createdPoint.id,
          approve: true,
        )).errorOrNull,
        isA<AuthorizationException>(),
      );

      // 2. Admin approves feeding point -> appears on map & creator notified.
      final approvedPoint = (await pointRepo.reviewFeedingPoint(
        admin: admin,
        feedingPointId: createdPoint.id,
        approve: true,
      )).valueOrNull!;
      expect(approvedPoint.registrationStatus, 'approved');
      expect((await pointRepo.getApproved()).valueOrNull!.length, 1);

      // 3. Admin creates schedule & assigns volunteer.
      final start = DateTime.now().toUtc().add(const Duration(hours: 2));
      final end = start.add(const Duration(hours: 1));
      final schedules = (await scheduleRepo.createSchedule(
        admin: admin,
        feedingPointId: approvedPoint.id,
        start: start,
        end: end,
        frequency: 'once',
        volunteerIds: [volunteerDbId.toString()],
        notes: 'Morning feed',
      )).valueOrNull!;
      expect(schedules.length, 1);

      // 4. Volunteer accepts, starts, and completes duty with photo proof.
      final tasks = (await volunteerRepo.getMyAssignments(
        volunteer,
      )).valueOrNull!;
      final duty = tasks.single;
      await volunteerRepo.updateAssignmentStatus(
        volunteer: volunteer,
        assignmentId: duty.assignmentId,
        status: 'accepted',
      );
      await volunteerRepo.startFeedingActivity(
        volunteer: volunteer,
        assignmentId: duty.assignmentId,
      );
      final report = (await volunteerRepo.completeFeedingActivity(
        volunteer: volunteer,
        assignmentId: duty.assignmentId,
        notes: 'All 8 dogs fed with fresh water.',
        photos: [
          FeedingCompletionPhoto(
            fileName: 'proof.png',
            mimeType: 'image/png',
            bytes: Uint8List.fromList(const [137, 80, 78, 71, 13, 10, 26, 10]),
          ),
        ],
      )).valueOrNull!;
      expect(report.verificationStatus, 'pending');

      // 5. Admin verifies feeding report.
      final reviewed = (await volunteerRepo.reviewFeedingReport(
        admin: admin,
        reportId: report.reportId,
        verificationStatus: 'approved',
        note: 'Clear photo verified.',
      )).valueOrNull!;
      expect(reviewed.verificationStatus, 'approved');

      // 6. Seed stock & run full supply request -> approve -> assign -> deliver.
      final stock = (await supplyRepo.createItem(
        admin: admin,
        item: SupplyInventoryModel(
          feedingPointId: approvedPoint.id,
          itemName: 'Park Kibble',
          category: 'dry_food',
          quantity: 20,
          unit: 'kg',
          lowStockThreshold: 5,
          updatedByUserId: adminDbId.toString(),
        ),
      )).valueOrNull!;

      final request = (await supplyRepo.submitRequest(
        requester: volunteer,
        feedingPointId: approvedPoint.id,
        category: 'dry_food',
        itemName: 'Park Kibble',
        quantity: 5,
        unit: 'kg',
      )).valueOrNull!;
      await supplyRepo.approveRequest(admin: admin, requestId: request.id);
      await supplyRepo.assignVolunteerToRequest(
        admin: admin,
        requestId: request.id,
        volunteerUserId: volunteerDbId.toString(),
      );
      final delivery = (await supplyRepo.confirmDelivery(
        admin: admin,
        requestId: request.id,
        inventoryItemId: stock.id,
      )).valueOrNull!;
      expect(delivery.stockBalanceAfter, 15);

      // 7. Admin announcement & notification checks.
      final sent = (await notifRepo.sendAnnouncement(
        admin: admin,
        title: 'Weekend drive',
        body: 'Extra kibble available at central hub.',
      )).valueOrNull!;
      expect(sent, 3);

      final volunteerNotifs = (await notifRepo.getForUser(
        volunteer,
      )).valueOrNull!;
      expect(volunteerNotifs.length, greaterThanOrEqualTo(5));
      final unreadBefore = (await notifRepo.getUnreadCount(
        volunteer,
      )).valueOrNull!;
      expect(unreadBefore, volunteerNotifs.length);

      await notifRepo.markAsRead(
        user: volunteer,
        notificationId: volunteerNotifs.first.id,
      );
      expect(
        (await notifRepo.getUnreadCount(volunteer)).valueOrNull!,
        unreadBefore - 1,
      );

      await notifRepo.markAllAsRead(volunteer);
      expect((await notifRepo.getUnreadCount(volunteer)).valueOrNull!, 0);

      // Community member received approval + announcement notifications.
      final memberNotifs = (await notifRepo.getForUser(member)).valueOrNull!;
      expect(
        memberNotifs.map((n) => n.title),
        containsAll(['Feeding point approved', 'Weekend drive']),
      );

      // 8. Re-running alert sync does not duplicate notifications.
      final adminBefore = (await notifRepo.getForUser(admin)).valueOrNull!;
      final adminAfter = (await notifRepo.getForUser(admin)).valueOrNull!;
      expect(adminAfter.length, adminBefore.length);

      // 9. Verify live database-driven analytics (weekly & monthly).
      final weekly = (await analyticsRepo.getAdminAnalytics(
        admin: admin,
        period: AnalyticsPeriod.weekly,
      )).valueOrNull!;
      expect(weekly.totalVolunteers, 1);
      expect(weekly.totalApprovedFeedingPoints, 1);
      expect(weekly.coveredFeedingPoints, 1);
      expect(weekly.feedingLocationCoveragePercent, 100);
      expect(weekly.completedFeedingDuties, 1);
      expect(weekly.totalSupplyRequests, 1);
      expect(weekly.deliveredSupplyRequests, 1);
      expect(weekly.totalInventoryItems, 1);
      expect(weekly.weeklyActivity.length, 7);
      expect(weekly.monthlyActivity.length, 4);
      expect(weekly.volunteerParticipation.single.completedDuties, 1);

      final monthly = (await analyticsRepo.getAdminAnalytics(
        admin: admin,
        period: AnalyticsPeriod.monthly,
      )).valueOrNull!;
      expect(monthly.completedFeedingDuties, 1);
      expect(monthly.deliveredSupplyRequests, 1);
    },
  );
}
