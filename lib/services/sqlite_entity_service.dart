import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/services/database_service.dart';

/// Typed SQLite CRUD shared by the domain services.
abstract class SqliteEntityService<T extends BaseModel> {
  const SqliteEntityService({
    required this.databaseService,
    required this.tableName,
    required this.fromDatabaseRow,
  });

  final DatabaseService databaseService;
  final String tableName;
  final T Function(Map<String, Object?> row) fromDatabaseRow;

  Future<T> create(T item) async {
    _validate(item);
    final row = item.toDatabaseRow()..remove('id');
    final database = await databaseService.database;
    final id = await database.insert(tableName, row);
    return getById(id.toString());
  }

  Future<T> getById(String id) async {
    final databaseId = _parseId(id);
    final database = await databaseService.database;
    final rows = await database.query(
      tableName,
      where: 'id = ?',
      whereArgs: [databaseId],
      limit: 1,
    );
    if (rows.isEmpty) throw NotFoundException('$tableName record not found.');
    return fromDatabaseRow(rows.first);
  }

  Future<List<T>> getAll() async {
    final database = await databaseService.database;
    final rows = await database.query(tableName, orderBy: 'id ASC');
    return rows.map(fromDatabaseRow).toList(growable: false);
  }

  Future<T> update(T item) async {
    _validate(item);
    final id = _parseId(item.id);
    final row = item.toDatabaseRow()
      ..remove('id')
      ..remove('created_at')
      ..remove('updated_at');
    final database = await databaseService.database;
    final count = await database.update(
      tableName,
      row,
      where: 'id = ?',
      whereArgs: [id],
    );
    if (count == 0) throw NotFoundException('$tableName record not found.');
    return getById(id.toString());
  }

  Future<void> delete(String id) async {
    final databaseId = _parseId(id);
    final database = await databaseService.database;
    final count = await database.delete(
      tableName,
      where: 'id = ?',
      whereArgs: [databaseId],
    );
    if (count == 0) throw NotFoundException('$tableName record not found.');
  }

  void _validate(T item) {
    final message = item.validate();
    if (message != null) throw ValidationException(message);
  }

  int _parseId(String id) {
    final parsed = int.tryParse(id);
    if (parsed == null || parsed <= 0) {
      throw const ValidationException('A positive record ID is required.');
    }
    return parsed;
  }
}
