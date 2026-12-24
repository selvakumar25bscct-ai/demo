import 'package:strayspark/models/feeding_report_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/feeding_report_service.dart';

final class FeedingReportRepository
    extends SqliteRepository<FeedingReportModel> {
  const FeedingReportRepository({required FeedingReportService service})
    : super(service: service);
}
