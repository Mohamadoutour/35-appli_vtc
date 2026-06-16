import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import '../models/location_log.dart'; // Import the LocationLog model
import '../models/financial_log.dart'; // Import the FinancialLog model

class DatabaseService {
  static final DatabaseService _instance = DatabaseService._internal();
  factory DatabaseService() => _instance;
  DatabaseService._internal();

  static Database? _database;
  static const String _dbName = 'vtc_app.db';
  static const String _locationLogsTableName =
      'location_logs'; // Renamed for clarity
  static const String _financialLogsTableName =
      'financial_logs'; // New table name
  static const int _dbVersion =
      3; // Incremented version for new financial logs table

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
      CREATE TABLE $_locationLogsTableName (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        timestamp TEXT NOT NULL,
        latitude REAL NOT NULL,
        longitude REAL NOT NULL,
        address TEXT,
        mileage REAL, -- Now nullable
        logType TEXT NOT NULL,
        isSynced INTEGER NOT NULL DEFAULT 0, -- 0 = false, 1 = true
        sessionId TEXT,
        tripId TEXT,
        photoPath TEXT -- Added in v2
      )
    ''');
    // Also create the financial_logs table on initial creation if version is >= 3
    if (version >= 3) {
      await db.execute('''
        CREATE TABLE $_financialLogsTableName (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          locationLogId INTEGER, -- Foreign key to location_logs, nullable
          timestamp TEXT NOT NULL,
          advancePrice REAL NOT NULL,
          durationMinutes REAL NOT NULL,
          distanceKm REAL NOT NULL,
          passengerPrice REAL NOT NULL,
          netRevenue REAL NOT NULL,
          uberCommission REAL NOT NULL,
          receiptPhotoPath TEXT,
          FOREIGN KEY (locationLogId) REFERENCES $_locationLogsTableName(id) ON DELETE SET NULL
        )
      ''');
    }
  }

  /// Called when the database needs to be upgraded.
  /// Handles schema migrations between versions.
  Future<void> _onUpgrade(Database db, int oldVersion, int newVersion) async {
    // Use a batch for atomic operations
    final batch = db.batch();

    if (oldVersion < 2) {
      // --- Migration from v1 to v2 (already implemented) ---
      // 1. Add photoPath column
      batch.execute(
        'ALTER TABLE $_locationLogsTableName ADD COLUMN photoPath TEXT',
      );

      // 2. Recreate table to make mileage nullable (SQLite limitation)
      //    a. Rename old table
      batch.execute(
        'ALTER TABLE $_locationLogsTableName RENAME TO ${_locationLogsTableName}_old',
      );
      //    b. Create new table with correct schema (mileage nullable)
      batch.execute('''
        CREATE TABLE $_locationLogsTableName (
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
        INSERT INTO $_locationLogsTableName (id, timestamp, latitude, longitude, address, mileage, logType, isSynced, sessionId, tripId, photoPath)
        SELECT id, timestamp, latitude, longitude, address, mileage, logType, isSynced, sessionId, tripId, photoPath FROM ${_locationLogsTableName}_old
      '''); // Note: photoPath will be null for old rows
      //    d. Drop the old table
      batch.execute('DROP TABLE ${_locationLogsTableName}_old');
    }

    if (oldVersion < 3) {
      // --- Migration from v2 to v3 ---
      // Create the new financial_logs table
      batch.execute('''
        CREATE TABLE $_financialLogsTableName (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          locationLogId INTEGER, -- Foreign key to location_logs, nullable
          timestamp TEXT NOT NULL,
          advancePrice REAL NOT NULL,
          durationMinutes REAL NOT NULL,
          distanceKm REAL NOT NULL,
          passengerPrice REAL NOT NULL,
          netRevenue REAL NOT NULL,
          uberCommission REAL NOT NULL,
          receiptPhotoPath TEXT,
          FOREIGN KEY (locationLogId) REFERENCES $_locationLogsTableName(id) ON DELETE SET NULL
        )
      ''');
    }

    // Commit all operations in the batch
    await batch.commit();
  }

  // --- CRUD Operations for LocationLog ---

  /// Inserts a new LocationLog record into the database.
  /// Returns the id of the newly inserted row.
  Future<int> insertLog(LocationLog log) async {
    final db = await database;
    // Use toMap() which correctly formats data for SQLite (e.g., bool to int)
    final map = log.toMap();
    // Remove 'id' from the map as it's auto-incremented by the database
    map.remove('id');
    return await db.insert(
      _locationLogsTableName,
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
      _locationLogsTableName,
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
      _locationLogsTableName,
      {'isSynced': 1}, // Set isSynced to true (1)
      where: 'id IN ($placeholders)',
      whereArgs: logIds,
    );
  }

  /// (Optional) Retrieves all logs for debugging or display purposes.
  Future<List<LocationLog>> getAllLogs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _locationLogsTableName,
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
      _locationLogsTableName,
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
      _locationLogsTableName,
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
      _locationLogsTableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// (Optional) Clears the entire table. Use with caution!
  Future<int> clearAllLogs() async {
    final db = await database;
    return await db.delete(_locationLogsTableName);
  }

  // --- CRUD Operations for FinancialLog ---

  /// Inserts a new FinancialLog record into the database.
  /// Returns the id of the newly inserted row.
  Future<int> insertFinancialLog(FinancialLog log) async {
    final db = await database;
    final map = log.toMap();
    map.remove('id'); // Remove 'id' as it's auto-incremented
    return await db.insert(
      _financialLogsTableName,
      map,
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Retrieves all FinancialLog records.
  Future<List<FinancialLog>> getAllFinancialLogs() async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _financialLogsTableName,
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) {
      return FinancialLog.fromMap(maps[i]);
    });
  }

  /// Retrieves FinancialLog records for a specific LocationLog.
  Future<List<FinancialLog>> getFinancialLogsForLocationLog(
    int locationLogId,
  ) async {
    final db = await database;
    final List<Map<String, dynamic>> maps = await db.query(
      _financialLogsTableName,
      where: 'locationLogId = ?',
      whereArgs: [locationLogId],
      orderBy: 'timestamp DESC',
    );
    return List.generate(maps.length, (i) {
      return FinancialLog.fromMap(maps[i]);
    });
  }

  /// Updates an existing FinancialLog record.
  Future<int> updateFinancialLog(FinancialLog log) async {
    if (log.id == null) {
      throw ArgumentError('Cannot update a financial log without an ID.');
    }
    final db = await database;
    final map = log.toMap();
    return await db.update(
      _financialLogsTableName,
      map,
      where: 'id = ?',
      whereArgs: [log.id],
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// Deletes a FinancialLog record by its ID.
  Future<int> deleteFinancialLog(int id) async {
    final db = await database;
    return await db.delete(
      _financialLogsTableName,
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// Closes the database connection.
  Future<void> close() async {
    final db = await database;
    await db.close();
    _database = null; // Reset the static variable
  }

  /// Deletes the database file from the filesystem.
  Future<void> deleteDatabase() async {
    final documentsDirectory = await getApplicationDocumentsDirectory();
    final path = join(documentsDirectory.path, _dbName);
    await databaseFactory.deleteDatabase(path);
    _database = null;
  }
}
