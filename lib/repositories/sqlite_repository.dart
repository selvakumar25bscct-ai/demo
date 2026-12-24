import 'package:strayspark/core/errors/app_exception.dart';
import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/base_model.dart';
import 'package:strayspark/repositories/base_repository.dart';
import 'package:strayspark/services/sqlite_entity_service.dart';

/// Adapts the throwing service API to the application's [Result] convention.
class SqliteRepository<T extends BaseModel> implements BaseRepository<T> {
  const SqliteRepository({required this.service});

  final SqliteEntityService<T> service;

  @override
  Future<Result<T>> create(T item) =>
      _run(() => service.create(item), 'Unable to create record.');

  @override
  Future<Result<T>> getById(String id) =>
      _run(() => service.getById(id), 'Unable to load record.');

  @override
  Future<Result<List<T>>> getAll() =>
      _run(service.getAll, 'Unable to load records.');

  @override
  Future<Result<T>> update(T item) =>
      _run(() => service.update(item), 'Unable to update record.');

  @override
  Future<Result<void>> save(T item) => _run(() async {
    if (item.id.isEmpty) {
      await service.create(item);
    } else {
      await service.update(item);
    }
  }, 'Unable to save record.');

  @override
  Future<Result<void>> delete(String id) => _run(() async {
    await service.delete(id);
  }, 'Unable to delete record.');

  Future<Result<R>> _run<R>(
    Future<R> Function() operation,
    String storageMessage,
  ) async {
    try {
      return Success(await operation());
    } on AppException catch (error) {
      return Failure(error);
    } on Exception catch (error, stackTrace) {
      return Failure(
        StorageException(storageMessage, cause: error, stackTrace: stackTrace),
      );
    }
  }
}
