import 'package:flutter/foundation.dart'; // For @immutable
import 'package:vtc_geoloc_v0_0/core/services/location_service.dart'; // For LocationData

// Using the existing enum, could be moved here or kept separate
import '../screens/tracking_screen.dart' show DriverState;

@immutable
class TrackingState {
  final DriverState driverState;
  final LocationData? currentLocation; // Holds position and address
  final bool isLoadingLocation;
  final String? locationError;
  final bool isProcessingAction; // e.g., saving log after button press
  final String? actionError;
  // Add other relevant state fields here
  final DateTime? startTime; // Changed to DateTime?
  final double? startMileage; // Changed to double?
  final String? currentSessionId; // Added
  final String? currentTripId; // Added

  const TrackingState({
    this.driverState = DriverState.horsService,
    this.currentLocation,
    this.isLoadingLocation = false,
    this.locationError,
    this.isProcessingAction = false,
    this.actionError,
    this.startTime,
    this.startMileage,
    this.currentSessionId, // Added
    this.currentTripId, // Added
  });

  // Helper method to create a copy with updated values
  TrackingState copyWith({
    DriverState? driverState,
    LocationData? currentLocation,
    bool? isLoadingLocation,
    String? locationError,
    bool? clearLocationError, // Flag to explicitly clear the error
    bool? isProcessingAction,
    String? actionError,
    bool? clearActionError, // Flag to explicitly clear the error
    DateTime? startTime, // Changed to DateTime?
    double? startMileage, // Changed to double?
    String? currentSessionId, // Added
    String? currentTripId, // Added
  }) {
    // Handle nullable mileage update carefully in copyWith
    // If startMileage is explicitly passed as null, use null.
    // Otherwise, use the passed value or the original value.
    final double? finalStartMileage =
        startMileage == null && this.startMileage != null
            ? (startMileage ?? this.startMileage)
            : startMileage;

    return TrackingState(
      driverState: driverState ?? this.driverState,
      // Handle optional value update carefully
      currentLocation: currentLocation ?? this.currentLocation,
      isLoadingLocation: isLoadingLocation ?? this.isLoadingLocation,
      locationError: clearLocationError == true
          ? null
          : locationError ?? this.locationError,
      isProcessingAction: isProcessingAction ?? this.isProcessingAction,
      actionError:
          clearActionError == true ? null : actionError ?? this.actionError,
      startTime: startTime ?? this.startTime,
      // startMileage: startMileage ?? this.startMileage, // Use finalStartMileage
      startMileage: finalStartMileage,
      currentSessionId: currentSessionId ?? this.currentSessionId, // Added
      currentTripId: currentTripId ?? this.currentTripId, // Added
    );
  }
}
