import 'dart:async';
import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class LocalDatabase {
  static final LocalDatabase instance = LocalDatabase._init();
  static Database? _database;
  Future<Database>? _opening;

  LocalDatabase._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await (_opening ??= _initDB('get_fit_gym.db'));
    return _database!;
  }

  /// Allows setting an in-memory or mock database for unit testing
  static void setDatabaseForTesting(Database? db) {
    _database = db;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = p.join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 3,
      onCreate: (db, version) async {
        await _createDB(db, version);
        await _upgradeCatalog(db);
        await upgradeReminders(db);
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) await _upgradeCatalog(db);
        if (oldVersion < 3) await upgradeReminders(db);
      },
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
      CREATE TABLE schedules (
        id TEXT PRIMARY KEY,
        owner TEXT NOT NULL,
        name TEXT NOT NULL,
        weekdays TEXT NOT NULL,
        exercises TEXT NOT NULL,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE workout_logs (
        id TEXT PRIMARY KEY,
        owner TEXT NOT NULL,
        type TEXT NOT NULL,
        status TEXT,
        schedule_id TEXT,
        schedule_name TEXT,
        start_time TEXT,
        end_time TEXT,
        completed_at TEXT,
        created_at TEXT NOT NULL,
        accumulated_seconds INTEGER DEFAULT 0,
        duration_seconds INTEGER DEFAULT 0,
        exercises TEXT,
        metadata TEXT,
        exercise_name TEXT,
        sets INTEGER,
        reps INTEGER,
        weight_kg REAL
      )
    ''');
  }

  Future<void> _upgradeCatalog(Database db) async {
    await db.execute(
      'CREATE TABLE exercise_catalog (id TEXT PRIMARY KEY, snapshot TEXT NOT NULL)',
    );
    await db.execute(
      'CREATE TABLE catalog_state (id INTEGER PRIMARY KEY, cursor TEXT, complete INTEGER NOT NULL DEFAULT 0, total INTEGER NOT NULL DEFAULT 0, cursors TEXT NOT NULL DEFAULT "[]")',
    );
    await db.execute(
      'CREATE TABLE favorites (id TEXT PRIMARY KEY, snapshot TEXT NOT NULL)',
    );
    await db.execute(
      'ALTER TABLE schedules ADD COLUMN reminder_minutes INTEGER',
    );
    await db.execute(
      'CREATE TABLE schedule_occurrences (id INTEGER PRIMARY KEY AUTOINCREMENT, schedule_id TEXT NOT NULL, name TEXT NOT NULL, due_at TEXT NOT NULL, status TEXT NOT NULL DEFAULT "scheduled", UNIQUE(schedule_id, due_at))',
    );
  }

  static Future<void> upgradeReminders(Database db) async {
    await db.execute(
      'ALTER TABLE schedules ADD COLUMN workout_minutes INTEGER',
    );
    await db.execute(
      'ALTER TABLE schedules ADD COLUMN reminder_enabled INTEGER NOT NULL DEFAULT 0',
    );
  }

  Future<void> close() async {
    final db = _database;
    if (db != null) {
      await db.close();
      _database = null;
    }
  }
}
