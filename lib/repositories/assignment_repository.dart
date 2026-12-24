import 'package:strayspark/models/volunteer_assignment_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/assignment_service.dart';

final class AssignmentRepository
    extends SqliteRepository<VolunteerAssignmentModel> {
  const AssignmentRepository({required AssignmentService service})
    : super(service: service);
}
