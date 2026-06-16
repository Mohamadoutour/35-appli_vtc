import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../services/location_service.dart';
import '../services/database_service.dart';

/// Provider for the LocationService instance.
final locationServiceProvider = Provider<LocationService>((ref) {
  return LocationService();
});

/// Provider for the DatabaseService instance.
/// Note: Database initialization might be better handled asynchronously
/// if it becomes complex, potentially using a FutureProvider initially.
final databaseServiceProvider = Provider<DatabaseService>((ref) {
  // Assuming DatabaseService uses a singleton pattern or similar
  // If DatabaseService() itself performs async init, adjust accordingly.
  return DatabaseService();
});
