import 'package:strayspark/models/feeding_report_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class FeedingReportService
    extends SqliteEntityService<FeedingReportModel> {
  const FeedingReportService({required super.databaseService})
    : super(
        tableName: 'feeding_reports',
        fromDatabaseRow: FeedingReportModel.fromDatabaseRow,
      );
}
