import 'package:sqflite/sqflite.dart';

/// Contract for local database lifecycle management.
///
/// Concrete database implementations belong in `lib/services/` and are
/// consumed only by repositories, keeping database logic separate from UI.
abstract interface class DatabaseService {
  bool get isInitialized;

  Future<Database> get database;

  Future<void> initialize();

  Future<void> close();
}
