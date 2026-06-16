/// Enum defining the different types of location log events.
enum LogType {
  START_SESSION, // Beginning of the work session
  PRE_PICKUP, // Arrival at the pickup location before starting the trip
  END_TRIP, // Arrival at the destination with the client
  END_SESSION // End of the work session
}

/// Represents a single location log entry in the database.
class LocationLog {
  final int? id; // Nullable for insertion, non-null when retrieved
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final String? address; // Nullable if geocoding fails
  final double?
      mileage; // Using double for potential decimal mileage - NOW NULLABLE
  final LogType logType;
  final bool isSynced;
  final String? sessionId; // Optional: To group logs of the same session
  final String? tripId; // Optional: To link PRE_PICKUP and END_TRIP
  final String? photoPath; // Optional: Path to the mileage photo

  LocationLog({
    this.id,
    required this.timestamp,
    required this.latitude,
    required this.longitude,
    this.address,
    this.mileage, // Made optional
    required this.logType,
    this.isSynced = false, // Default to not synced
    this.sessionId,
    this.tripId,
    this.photoPath, // Added to constructor
  });

  /// Converts this LocationLog instance into a Map suitable for sqflite.
  /// The keys must correspond to the names of the columns in the database table.
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      // Store DateTime as ISO 8601 string for compatibility and readability
      'timestamp': timestamp.toIso8601String(),
      'latitude': latitude,
      'longitude': longitude,
      'address': address,
      'mileage': mileage, // Stays as double? (nullable)
      // Store enum as its string representation
      'logType': logType.toString().split('.').last,
      // Store boolean as integer (0 for false, 1 for true) in SQLite
      'isSynced': isSynced ? 1 : 0,
      'sessionId': sessionId,
      'tripId': tripId,
      'photoPath': photoPath, // Add photoPath
    };
  }

  /// Creates a LocationLog instance from a Map retrieved from sqflite.
  factory LocationLog.fromMap(Map<String, dynamic> map) {
    return LocationLog(
      id: map['id'] as int?,
      // Parse ISO 8601 string back to DateTime
      timestamp: DateTime.parse(map['timestamp'] as String),
      latitude: map['latitude'] as double,
      longitude: map['longitude'] as double,
      address: map['address'] as String?,
      mileage: map['mileage'] as double?, // Handle nullable double
      // Parse string back to enum
      logType: LogType.values.firstWhere(
        (e) => e.toString().split('.').last == map['logType'],
        orElse: () =>
            throw ArgumentError('Invalid logType string: ${map['logType']}'),
      ),
      // Convert integer back to boolean
      isSynced: (map['isSynced'] as int) == 1,
      sessionId: map['sessionId'] as String?,
      tripId: map['tripId'] as String?,
      photoPath: map['photoPath'] as String?, // Add photoPath
    );
  }

  /// Creates a copy of this LocationLog instance with potentially updated fields.
  LocationLog copyWith({
    int? id,
    DateTime? timestamp,
    double? latitude,
    double? longitude,
    String? address,
    double? mileage, // Keep nullable
    LogType? logType,
    bool? isSynced,
    String? sessionId,
    String? tripId,
    String? photoPath, // Add photoPath
  }) {
    // Handle nullable mileage in copyWith logic
    // If mileage is explicitly passed as null, use null.
    // Otherwise, use the passed value or the original value.
    final double? finalMileage = mileage == null && this.mileage != null
        ? (mileage ??
            this.mileage) // If passed mileage is null, keep original if not null
        : mileage; // Otherwise use the passed value (which could be null)

    return LocationLog(
      id: id ?? this.id,
      timestamp: timestamp ?? this.timestamp,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      address: address ?? this.address,
      // mileage: mileage ?? this.mileage, // Use finalMileage logic from above
      mileage: finalMileage,
      logType: logType ?? this.logType,
      isSynced: isSynced ?? this.isSynced,
      sessionId: sessionId ?? this.sessionId,
      tripId: tripId ?? this.tripId,
      photoPath: photoPath ?? this.photoPath, // Add photoPath
    );
  }
}
