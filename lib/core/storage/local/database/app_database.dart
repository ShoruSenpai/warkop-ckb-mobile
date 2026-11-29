import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

import '../../../errors/app_exception.dart' as app_errors;
import 'database_constants.dart';
import 'database_migrations.dart';

class AppDatabase {
  AppDatabase({
    DatabaseFactory? factory,
    Future<String> Function()? pathProvider,
    this.fileName = DatabaseConstants.fileName,
  }) : _factory = factory ?? databaseFactory,
       _pathProvider = pathProvider ?? getDatabasesPath;

  final DatabaseFactory _factory;
  final Future<String> Function() _pathProvider;
  final String fileName;
  Database? _database;

  Future<Database> get database async => _database ??= await open();

  Future<int> get version async => (await database).getVersion();

  Future<Database> open() async {
    final current = _database;
    if (current != null && current.isOpen) return current;

    if (fileName.trim().isEmpty || p.basename(fileName) != fileName) {
      throw ArgumentError.value(fileName, 'fileName');
    }
    final path = p.join(await _pathProvider(), fileName);
    final opened = await run(
      () => _factory.openDatabase(
        path,
        options: OpenDatabaseOptions(
          version: DatabaseConstants.version,
          onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
          onCreate: (db, version) async {
            await DatabaseMigrations.create(db);
            if (version >= 2) {
              await DatabaseMigrations.createGetResponseCache(db);
            }
          },
          onUpgrade: DatabaseMigrations.upgrade,
        ),
      ),
    );
    _database = opened;
    return opened;
  }

  Future<void> close() async {
    final current = _database;
    _database = null;
    if (current != null && current.isOpen) {
      await run(current.close);
    }
  }

  Future<T> run<T>(Future<T> Function() operation) async {
    try {
      return await operation();
    } on app_errors.AppException {
      rethrow;
    } on Exception {
      throw const app_errors.DatabaseException();
    }
  }
}
