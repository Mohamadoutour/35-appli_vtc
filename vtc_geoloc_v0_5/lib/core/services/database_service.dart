import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import '../models/location_log.dart'; // Import the LocationLog model

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;
  static const String _dbName = 'vtc_app.db';
  static const String _tableName = 'location_logs';
  static const int _dbVersion = 2; // Incremented version for migration

  /// Returns the singleton database instance, initializing it if necessary.
  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  /// Initializes the database connection and creates the table if it doesn't exist.
  Future<Database> _initDatabase() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, _dbName);

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade, // Added onUpgrade callback
    );
  }

  /// Called when the database is created for the first time.
  /// Defines the schema for the location_logs table.
  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE $_tableName (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        address TEXT,
        mileage REAL NOT NULL,
        logType TEXT NOT NULL,
        isSynced INTEGER NOT NULL DEFAULT 0, -- 0 = false, 1 = true
        sessionId TEXT,
        tripId TEXT
      )
    ''');
  }

  /// Called when the database needs to be upgraded.
  /// Handles schema migrations between versions.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Use a batch for atomic operations
    final batch = db.batch();

    if (oldVersion < 2) {
      // --- Migration from v1 to v2 ---
      // 1. Add photoPath column
      batch.execute('ALTER TABLE $_tableName ADD COLUMN photoPath TEXT');

      // 2. Recreate table to make mileage nullable (SQLite limitation)
      //    a. Rename old table
      batch.execute('ALTER TABLE $_tableName RENAME TO ${_tableName}_old');
      //    b. Create new table with correct schema (mileage nullable)
      batch.execute('''
        CREATE TABLE $_tableName (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          timestamp TEXT NOT NULL,
          latitude REAL NOT NULL,
          longitude REAL NOT NULL,
          address TEXT,
          mileage REAL, 
          logType TEXT NOT NULL,
          isSynced INTEGER NOT NULL DEFAULT 0,
          sessionId TEXT,
          tripId TEXT,
          photoPath TEXT 
        )
      ''');
      //    c. Copy data from old table to new table
      batch.execute('''
        INSERT INTO $_tableName (id, timestamp, latitude, longitude, address, mileage, logType, isSynced, sessionId, tripId, photoPath)
        SELECT id, timestamp, latitude, longitude, address, mileage, logType, isSynced, sessionId, tripId, photoPath FROM ${_tableName}_old
      '''); // Note: photoPath will be null for old rows
      //    d. Drop the old table
      batch.execute('DROP TABLE ${_tableName}_old');

      // Add more migrations here using 'else if (oldVersion < X)' for future versions
    }
    // else if (oldVersion < 3) {
    //   // Migrations for v3
    // }

    // Commit all operations in the batch
    await batch.commit();
  }

  // --- CRUD Operations ---

  /// Inserts a new LocationLog record into the database.
  /// Returns the id of the newly inserted row.
  Future<int> insertLog(LocationLog log) async {
    final db = await database;
    // Use toMap() which correctly formats data for SQLite (e.g., bool to int)
    final map = log.toMap();
    // Remove 'id' from the map as it's auto-incremented by the database
    map.remove('id');
    return await db.insert(
      _tableName,
      map,
      conflictAlgorithm:
          ConflictAlgorithm.replace, // Or handle conflicts differently
    );
  }

  /// Retrieves all LocationLog records that have not yet been synced.
  /// Returns a list of LocationLog objects.
  Future<List<LocationLog>> getUnsyncedLogs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      where: 'isSynced = ?',
      whereArgs: [0], // 0 represents false
      orderBy: 'timestamp ASC', // Optional: order by time
    );

    // Convert the List<Map<String, dynamic>> into a List<LocationLog>.
    return List.generate(maps.length, (i) {
      return LocationLog.fromMap(maps[i]);
    });
  }

  /// Marks a list of LocationLog records as synced in the database.
  /// Takes a list of log IDs to update.
  /// Returns the number of rows affected.
  Future<int> markLogsAsSynced(List<int> logIds) async {
    if (logIds.isEmpty) return 0;

    final db = await database;
    // Create a string of placeholders for the IN clause
    final placeholders = List.filled(logIds.length, '?').join(',');

    return await db.update(
      _tableName,
      {'isSynced': 1}, // Set isSynced to true (1)
      where: 'id IN ($placeholders)',
      whereArgs: logIds,
    );
  }

  /// (Optional) Retrieves all logs for debugging or display purposes.
  Future<List<LocationLog>> getAllLogs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) {
      return LocationLog.fromMap(maps[i]);
    });
  }

  /// Updates an existing LocationLog record in the database.
  /// Requires the log object to have a valid `id`.
  /// Returns the number of rows affected (should be 1 if successful).
  Future<int> updateLog(LocationLog log) async {
    if (log.id == null) {
      throw ArgumentError('Cannot update a log without an ID.');
    }
    final db = await database;
    final map = log.toMap();
    return await db.update(
      _tableName,
      map,
      where: 'id = ?',
      whereArgs: [log.id],
      conflictAlgorithm: ConflictAlgorithm.replace, // Or fail/ignore
    );
  }

  /// Retrieves the most recent LocationLog entry from the database.
  /// Returns null if the table is empty.
  Future<LocationLog?> getLastLog() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _tableName,
      orderBy: 'timestamp DESC', // Order by time descending
      limit: 1, // Get only the latest one
    );

    if (maps.isNotEmpty) {
      return LocationLog.fromMap(maps.first);
    } else {
      return null;
    }
  }

  /// (Optional) Deletes a log by its ID.
  Future<int> deleteLog(int id) async {
    final db = await database;
    return await db.delete(
      _tableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// (Optional) Clears the entire table. Use with caution!
  Future<int> clearAllLogs() async {
    final db = await database;
    return await db.delete(_tableName);
  }

  /// Closes the database connection.
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null; // Reset the static variable
  }
}
