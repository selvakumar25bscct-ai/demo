import 'package:strayspark/models/user_model.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

final class UserService extends SqliteEntityService<UserModel> {
  const UserService({required super.databaseService})
    : super(tableName: 'users', fromDatabaseRow: UserModel.fromDatabaseRow);
}
