import 'package:strayspark/core/result/result.dart';
import 'package:strayspark/models/base_model.dart';

/// Generic repository contract separating data access from application logic.
///
/// Concrete repositories wrap services and return [Result] values instead of
/// leaking raw driver or platform exceptions to providers and UI.
abstract interface class BaseRepository<T extends BaseModel> {
  Future<Result<T>> create(T item);

  Future<Result<T>> getById(String id);

  Future<Result<List<T>>> getAll();

  Future<Result<T>> update(T item);

  /// Creates an item with no ID or updates an item with an existing ID.
  ///
  /// Prefer [create] or [update] when the caller needs the persisted model.
  Future<Result<void>> save(T item);

  Future<Result<void>> delete(String id);
}
