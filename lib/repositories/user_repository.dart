import 'package:strayspark/models/user_model.dart';
import 'package:strayspark/repositories/sqlite_repository.dart';
import 'package:strayspark/services/user_service.dart';

final class UserRepository extends SqliteRepository<UserModel> {
  const UserRepository({required UserService service})
    : super(service: service);
}
