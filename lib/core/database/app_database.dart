import 'package:enjaz_app/core/database/database_schema.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// نقطة الوصول المركزية لقاعدة بيانات SQLite المحلية لتطبيق إنجاز.
class AppDatabase {
  AppDatabase._(this._db);

  final Database _db;

  Database get raw => _db;

  bool get isOpen => _db.isOpen;

  /// فتح قاعدة البيانات الإنتاجية على Android/iOS.
  static Future<AppDatabase> open({
    String fileName = 'enjaz.db',
    DatabaseFactory? factory,
  }) async {
    final dbFactory = factory ?? databaseFactory;
    final dir = await dbFactory.getDatabasesPath();
    final dbPath = p.join(dir, fileName);
    final db = await dbFactory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: DatabaseSchema.currentVersion,
        onConfigure: _onConfigure,
        onCreate: _onCreate,
        onUpgrade: _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  /// فتح قاعدة بيانات في الذاكرة لاختبارات الوحدة والتكامل.
  static Future<AppDatabase> openInMemory({
    required DatabaseFactory factory,
    int version = DatabaseSchema.currentVersion,
    Future<void> Function(Database db, int version)? customOnCreate,
    Future<void> Function(Database db, int oldVersion, int newVersion)?
    customOnUpgrade,
  }) async {
    final db = await factory.openDatabase(
      inMemoryDatabasePath,
      options: OpenDatabaseOptions(
        version: version,
        singleInstance: false,
        onConfigure: _onConfigure,
        onCreate: customOnCreate ?? _onCreate,
        onUpgrade: customOnUpgrade ?? _onUpgrade,
      ),
    );
    return AppDatabase._(db);
  }

  static Future<void> _onConfigure(Database db) async {
    await db.execute('PRAGMA foreign_keys = ON');
  }

  static Future<void> _onCreate(Database db, int version) async {
    final batch = db.batch();
    for (final statement in DatabaseSchema.createV1Statements) {
      batch.execute(statement);
    }
    await batch.commit(noResult: true);
  }

  /// ترقيات مستقبلية منظمة دون حذف بيانات المستخدم.
  static Future<void> _onUpgrade(
    Database db,
    int oldVersion,
    int newVersion,
  ) async {
    if (oldVersion < 2) {
      for (final statement in DatabaseSchema.upgradeV1ToV2Statements) {
        await db.execute(statement);
      }
    }
  }

  /// تنفيذ عملية مركبة ذرياً داخل معاملة SQLite.
  Future<T> transaction<T>(Future<T> Function(Transaction txn) action) {
    return _db.transaction(action);
  }

  Future<void> close() async {
    if (_db.isOpen) {
      await _db.close();
    }
  }
}
