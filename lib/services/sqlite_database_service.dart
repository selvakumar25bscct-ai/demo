import 'package:path/path.dart' as path;
import 'package:sqflite/sqflite.dart';
import 'package:strayspark/services/database_schema.dart';
import 'package:strayspark/services/database_service.dart';

/// Persistent, versioned SQLite connection for the StraySpark app.
final class SqliteDatabaseService implements DatabaseService {
  SqliteDatabaseService({this.factory, this._databasePath});

  static const String databaseName = 'strayspark.db';

  final DatabaseFactory? factory;
  final String? _databasePath;
  Database? _database;
  Future<Database>? _openingDatabase;

  @override
  bool get isInitialized => _database?.isOpen ?? false;

  @override
  Future<Database> get database async {
    await initialize();
    return _database!;
  }

  @override
  Future<void> initialize() async {
    if (isInitialized) return;

    final pendingOpen = _openingDatabase;
    if (pendingOpen != null) {
      _database = await pendingOpen;
      return;
    }

    final openFuture = _openDatabase();
    _openingDatabase = openFuture;
    try {
      _database = await openFuture;
    } finally {
      if (identical(_openingDatabase, openFuture)) {
        _openingDatabase = null;
      }
    }
  }

  @override
  Future<void> close() async {
    final pendingOpen = _openingDatabase;
    if (pendingOpen != null) {
      _database = await pendingOpen;
    }

    final currentDatabase = _database;
    if (currentDatabase == null || !currentDatabase.isOpen) {
      _database = null;
      return;
    }

    await currentDatabase.close();
    _database = null;
  }

  Future<Database> _openDatabase() async {
    final activeFactory = factory ?? databaseFactory;
    final databasePath =
        _databasePath ??
        path.join(await activeFactory.getDatabasesPath(), databaseName);

    return activeFactory.openDatabase(
      databasePath,
      options: OpenDatabaseOptions(
        version: DatabaseSchema.version,
        onConfigure: (database) async {
          await database.execute('PRAGMA foreign_keys = ON');
          await database.execute('PRAGMA busy_timeout = 5000');
        },
        onCreate: (database, version) => DatabaseSchema.create(database),
        onUpgrade: _onUpgrade,
        onOpen: _verifyForeignKeys,
      ),
    );
  }

  Future<void> _onUpgrade(
    Database database,
    int oldVersion,
    int newVersion,
  ) async {
    for (var version = oldVersion + 1; version <= newVersion; version++) {
      switch (version) {
        case 1:
          await DatabaseSchema.create(database);
        case 2:
          await DatabaseSchema.createAuthUserLinks(database);
        case 3:
          await DatabaseSchema.migrateFeedingPoints(database);
        case 4:
<<<<<<< HEAD
          await DatabaseSchema.migrateFeedingPointApprovals(database);
=======
          await DatabaseSchema.migrateFeedingSchedules(database);
        case 5:
          await DatabaseSchema.migrateVolunteerTaskStatuses(database);
        case 6:
          await DatabaseSchema.migrateFeedingExecution(database);
        case 7:
          await DatabaseSchema.migrateFeedingReportVerification(database);
        case 8:
          await DatabaseSchema.migrateFoodInventory(database);
        case 9:
          await DatabaseSchema.migrateSupplyRequestsAndDeliveries(database);
        case 10:
          await DatabaseSchema.migrateLocalAuth(database);
>>>>>>> 5344c40911ff2f0eabe8b962631308e3e4b2eac5
        default:
          throw StateError(
            'No database migration exists for version $version.',
          );
      }
    }
  }

  Future<void> _verifyForeignKeys(Database database) async {
    final result = await database.rawQuery('PRAGMA foreign_keys');
    final enabled = result.single.values.single;
    if (enabled != 1) {
      throw StateError('SQLite foreign-key enforcement is not enabled.');
    }
  }
}
