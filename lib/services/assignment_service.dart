import 'package:strayspark/models/volunteer_assignment_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class AssignmentService
    extends SqliteEntityService<VolunteerAssignmentModel> {
  const AssignmentService({required super.databaseService})
    : super(
        tableName: 'volunteer_assignments',
        fromDatabaseRow: VolunteerAssignmentModel.fromDatabaseRow,
      );
}
