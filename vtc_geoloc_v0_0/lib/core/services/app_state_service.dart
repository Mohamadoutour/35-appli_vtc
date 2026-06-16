import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
import 'package:shared_preferences/shared_preferences.dart';
import 'package:vtc_geoloc_v0_0/features/tracking/presentation/state/tracking_state.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart'; // Import Riverpod
import 'package:shared_preferences/shared_preferences.dart';
import 'package:geolocator/geolocator.dart'; // Import Position
import 'package:vtc_geoloc_v0_0/features/tracking/presentation/state/tracking_state.dart';
import 'package:vtc_geoloc_v0_0/features/tracking/presentation/screens/tracking_screen.dart'
    show DriverState; // Import DriverState
import 'package:vtc_geoloc_v0_0/core/services/location_service.dart'; // Import LocationData
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart'; // Import LocationLog (though not used directly in restored state)
import 'dart:developer' as developer;

/// Service responsible for persisting and retrieving the application's tracking state.
class AppStateService {
  // Keys for SharedPreferences
  static const String _driverStateKey = 'driverState';
  static const String _startTimeKey = 'startTime'; // Will store ISO8601 String
  static const String _startMileageKey = 'startMileage'; // Will store double
  static const String _currentLatKey = 'currentLat'; // Will store double
  static const String _currentLonKey = 'currentLon'; // Will store double
  static const String _currentAddressKey =
      'currentAddress'; // Will store String
  // Keys for fields added to TrackingState
  static const String _sessionIdKey = 'sessionId'; // Uncommented
  static const String _tripIdKey = 'tripId'; // Uncommented

  /// Saves the relevant parts of the TrackingState to SharedPreferences.
  Future<void> saveTrackingState(TrackingState state) async {
    // TODO: Add saving for sessionId and tripId once added to TrackingState
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
          _driverStateKey, state.driverState.toString().split('.').last);

      // Handle startTime (now DateTime?)
      if (state.startTime != null) {
        await prefs.setString(_startTimeKey,
            state.startTime!.toIso8601String()); // Save as ISO string
      } else {
        await prefs.remove(_startTimeKey);
      }

      // Handle startMileage (now double?)
      if (state.startMileage != null) {
        await prefs.setDouble(
            _startMileageKey, state.startMileage!); // Save directly as double
      } else {
        await prefs.remove(_startMileageKey);
      }

      // Handle currentLocation (LocationData?)
      if (state.currentLocation != null) {
        // Access lat/lon via position object
        await prefs.setDouble(
            _currentLatKey, state.currentLocation!.position.latitude);
        await prefs.setDouble(
            _currentLonKey, state.currentLocation!.position.longitude);
        // currentAddress is part of LocationData
        if (state.currentLocation!.address != null) {
          await prefs.setString(
              _currentAddressKey, state.currentLocation!.address!);
        } else {
          await prefs.remove(_currentAddressKey);
        }
      } else {
        await prefs.remove(_currentLatKey);
        await prefs.remove(_currentLonKey);
        await prefs.remove(_currentAddressKey);
      }

      // Save sessionId and tripId (now added to TrackingState)
      if (state.currentSessionId != null) {
        await prefs.setString(_sessionIdKey, state.currentSessionId!);
      } else {
        await prefs.remove(_sessionIdKey);
      }
      if (state.currentTripId != null) {
        await prefs.setString(_tripIdKey, state.currentTripId!);
      } else {
        await prefs.remove(_tripIdKey);
      }

      developer.log('Tracking state saved successfully.');
    } catch (e) {
      developer.log('Error saving tracking state: $e');
      // Handle error appropriately, maybe log to a more persistent store or notify user
    }
  }

  /// Loads the TrackingState from SharedPreferences.
  /// Returns null if no state is saved or if an error occurs.
  Future<TrackingState?> loadTrackingState() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      final driverStateString = prefs.getString(_driverStateKey);
      if (driverStateString == null) {
        developer.log('No saved tracking state found.');
        return null; // No saved state
      }

      final driverState = DriverState.values.firstWhere(
          (e) => e.toString().split('.').last == driverStateString,
          orElse: () => DriverState
              .horsService // Use correct enum value from tracking_screen.dart
          );

      // Only restore if not offDuty/HorsService (or handle specific states you want to restore)
      // Using horsService as the non-restorable state based on TrackingState default
      if (driverState == DriverState.horsService) {
        developer.log('Saved state is OffDuty/HorsService, not restoring.');
        await clearTrackingState(); // Clear potentially inconsistent state
        return null;
      }

      // Load values
      final startTimeString = prefs.getString(_startTimeKey);
      final startMileage = prefs.getDouble(_startMileageKey); // Load as double
      final currentLat = prefs.getDouble(_currentLatKey);
      final currentLon = prefs.getDouble(_currentLonKey);
      final currentAddress = prefs.getString(_currentAddressKey);
      // Load sessionId and tripId
      final sessionId = prefs.getString(_sessionIdKey); // Uncommented
      final tripId = prefs.getString(_tripIdKey); // Uncommented

      // Reconstruct LocationData if lat/lon exist
      LocationData? currentLocationData;
      if (currentLat != null && currentLon != null) {
        // Reconstruct Position object
        final position = Position(
          latitude: currentLat,
          longitude: currentLon,
          timestamp: DateTime
              .now(), // Use current time or load saved time if available
          accuracy: 0.0, // Accuracy is unknown from saved state
          altitude: 0.0, // Altitude is unknown
          altitudeAccuracy: 0.0, // Accuracy is unknown
          heading: 0.0, // Heading is unknown
          headingAccuracy: 0.0, // Accuracy is unknown
          speed: 0.0, // Speed is unknown
          speedAccuracy: 0.0, // Accuracy is unknown
        );
        // Create LocationData with the reconstructed Position
        currentLocationData = LocationData(
            position: position, address: currentAddress // Address might be null
            );
      }

      developer.log('Saved tracking state loaded successfully.');
      // Reconstruct the state using the correct constructor parameters from tracking_state.dart
      // Convert loaded types back to the types expected by TrackingState constructor
      return TrackingState(
        driverState: driverState,
        startTime: startTimeString != null
            ? DateTime.parse(startTimeString)
            : null, // Parse ISO string
        startMileage: startMileage, // Pass double? directly
        currentLocation: currentLocationData, // Pass reconstructed LocationData
        isLoadingLocation: false, // Assume not loading on restore
        locationError: null, // Assume no error on restore
        isProcessingAction: false, // Assume not processing on restore
        actionError: null, // Assume no error on restore
        // Pass sessionId and tripId
        currentSessionId: sessionId, // Uncommented
        currentTripId: tripId, // Uncommented
      );
    } catch (e) {
      developer.log('Error loading tracking state: $e'); // Log the error
      // Consider clearing potentially corrupted state if loading fails
      await clearTrackingState();
      return null; // Return null on error
    }
  }

  /// Clears the saved tracking state from SharedPreferences.
  Future<void> clearTrackingState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_driverStateKey);
      await prefs.remove(_startTimeKey);
      await prefs.remove(_startMileageKey);
      await prefs.remove(_currentLatKey);
      await prefs.remove(_currentLonKey);
      await prefs.remove(_currentAddressKey);
      // Clear sessionId and tripId
      await prefs.remove(_sessionIdKey); // Uncommented
      await prefs.remove(_tripIdKey); // Uncommented
      developer.log('Saved tracking state cleared.');
    } catch (e) {
      developer.log('Error clearing tracking state: $e');
    }
  }
}

// Provider for the AppStateService - Ensure Riverpod is imported
final appStateServiceProvider = Provider<AppStateService>((ref) {
  return AppStateService();
});
