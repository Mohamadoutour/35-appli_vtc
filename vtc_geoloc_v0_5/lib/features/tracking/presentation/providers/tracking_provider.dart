import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'package:vtc_geoloc_v0_0/core/services/database_service.dart';
import 'package:vtc_geoloc_v0_0/core/services/location_service.dart';
import 'package:vtc_geoloc_v0_0/core/services/app_state_service.dart'; // Import AppStateService
import 'package:geolocator/geolocator.dart'; // Import Geolocator
import '../state/tracking_state.dart';
import 'dart:developer' as developer;

// Re-import or define DriverState if not accessible globally
import '../screens/tracking_screen.dart' show DriverState;

class TrackingNotifier extends StateNotifier<TrackingState> {
  final Ref _ref;
  final LocationService _locationService;
  final DatabaseService _databaseService;
  final AppStateService _appStateService; // Added AppStateService

  // Keep track of the current session ID (example) - Now managed via state
  // String? _currentSessionId;
  // Keep track of the current trip ID (example) - Now managed via state
  // String? _currentTripId;

  TrackingNotifier(this._ref)
      : _locationService = _ref.read(locationServiceProvider),
        _databaseService = _ref.read(databaseServiceProvider),
        _appStateService = _ref.read(appStateServiceProvider), // Initialize
        super(const TrackingState()) {
    // Initialization logic moved to fetchInitialLocation or similar
    // Called from UI initState now
  }

  // --- Initialization & State Loading ---
  // This method now handles permission, loading state, and fetching location
  Future<void> fetchInitialLocation() async {
    developer.log('fetchInitialLocation called (includes init logic)...');
    if (state.isLoadingLocation) {
      developer.log('Already loading location, returning.');
      return;
    }
    // Reset errors and set loading
    state = state.copyWith(
        isLoadingLocation: true,
        clearLocationError: true,
        clearActionError: true);

    // --- Explicit Permission Request ---
    try {
      developer.log('Attempting to request location permission...');
      LocationPermission permission = await Geolocator.requestPermission();
      developer.log('Permission request result: $permission');
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        developer.log('Permission denied.');
        state = state.copyWith(
            locationError: "Permission de localisation refusée.",
            isLoadingLocation: false);
        return; // Stop if permission denied
      }
    } catch (e) {
      developer.log('Error during permission request: $e');
      state = state.copyWith(
          locationError: "Erreur permission: $e", isLoadingLocation: false);
      return; // Stop on error
    }
    // --- End Permission Request ---

    // --- Load Saved State ---
    TrackingState? loadedState;
    try {
      developer.log('Attempting to load saved state...');
      loadedState = await _appStateService.loadTrackingState();
      if (loadedState != null) {
        developer.log('Restored state: ${loadedState.driverState}');
        // Use loaded state as base, but keep loading flag for fresh location
        // Also copy session/trip IDs from loaded state
        state = loadedState.copyWith(
            isLoadingLocation: true,
            clearLocationError: true,
            clearActionError: true,
            // Ensure session/trip IDs from loaded state are in the current state
            currentSessionId: loadedState.currentSessionId,
            currentTripId: loadedState.currentTripId);
      } else {
        developer.log('No saved state found or state was OffDuty.');
      }
    } catch (e) {
      developer.log('Error loading saved state: $e');
      // Continue even if loading fails, just fetch fresh location
      state = state.copyWith(
          locationError: "Erreur chargement état: $e"); // Keep loading flag
    }
    // --- End Load Saved State ---

    // --- Fetch Current Location ---
    try {
      developer.log('Fetching current location data...');
      final locationData = await _locationService.getCurrentLocationData();
      developer.log('Location fetched: ${locationData.address}');
      // Update state with location, reset loading/error flags
      // Ensure we don't overwrite restored state fields unintentionally
      state = state.copyWith(
          currentLocation: locationData,
          isLoadingLocation: false,
          clearLocationError: true // Clear any previous location error
          );
      // If state wasn't restored (e.g., first launch or was OffDuty), set default driver state
      if (loadedState == null) {
        state = state.copyWith(driverState: DriverState.horsService);
      }
    } catch (e) {
      developer.log('Error fetching initial location: $e');
      state = state.copyWith(
        locationError: "Erreur localisation: ${e.toString()}",
        isLoadingLocation: false,
      );
    }
    // --- End Fetch Current Location ---
  }

  Future<void> refreshLocation() async {
    // Re-use fetchInitialLocation logic for refresh
    await fetchInitialLocation();
  }

  // --- Actions corresponding to UI buttons ---

  // Modified to accept nullable mileage and optional photoPath
  Future<void> startService({double? initialMileage, String? photoPath}) async {
    if (state.isProcessingAction) return;
    state = state.copyWith(isProcessingAction: true, clearActionError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();
      final now = DateTime.now();
      final newSessionId =
          now.millisecondsSinceEpoch.toString(); // Simple session ID

      final log = LocationLog(
        timestamp: now,
        latitude: locationData.position.latitude,
        longitude: locationData.position.longitude,
        address: locationData.address,
        mileage: initialMileage, // Can be null now
        logType: LogType.START_SESSION,
        sessionId: newSessionId,
        photoPath: photoPath, // Save photo path if provided
      );

      await _databaseService.insertLog(log);
      developer.log('Start Service Log inserted: ${log.toMap()}');

      // Update state AFTER successful operation
      state = state.copyWith(
        driverState: DriverState.enServiceRecherche,
        currentLocation: locationData, // Update location shown
        startTime: now, // Set start time in state
        startMileage:
            initialMileage, // Set start mileage in state (can be null)
        currentSessionId: newSessionId, // Set session ID in state
        currentTripId: null, // Clear any previous trip ID
        isProcessingAction: false,
      );
      await _appStateService.saveTrackingState(state); // Save state
    } catch (e) {
      developer.log('Error starting service: $e');
      state = state.copyWith(
          actionError: "Erreur Démarrage: ${e.toString()}",
          isProcessingAction: false);
    }
  }

  // Modified to accept nullable mileage and optional photoPath
  Future<void> foundClient({double? pickupMileage, String? photoPath}) async {
    if (state.isProcessingAction ||
        state.driverState != DriverState.enServiceRecherche) return;
    state = state.copyWith(isProcessingAction: true, clearActionError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();
      final newTripId =
          DateTime.now().millisecondsSinceEpoch.toString(); // Simple trip ID

      final log = LocationLog(
        timestamp: DateTime.now(),
        latitude: locationData.position.latitude,
        longitude: locationData.position.longitude,
        address: locationData.address,
        mileage: pickupMileage, // Can be null
        logType: LogType.PRE_PICKUP,
        sessionId: state.currentSessionId, // Use session ID from state
        tripId: newTripId,
        photoPath: photoPath, // Save photo path if provided
      );

      await _databaseService.insertLog(log);
      developer.log('Pre-Pickup Log inserted: ${log.toMap()}');

      // Update state
      state = state.copyWith(
        driverState: DriverState.enCourse,
        currentLocation: locationData, // Update location shown
        currentTripId: newTripId, // Set trip ID in state
        isProcessingAction: false,
      );
      await _appStateService.saveTrackingState(state); // Save state
    } catch (e) {
      developer.log('Error processing found client: $e');
      state = state.copyWith(
          actionError: "Erreur Prise en Charge: ${e.toString()}",
          isProcessingAction: false);
    }
  }

  // Modified to accept nullable mileage and optional photoPath
  Future<void> endTrip({double? endMileage, String? photoPath}) async {
    if (state.isProcessingAction || state.driverState != DriverState.enCourse)
      return;
    state = state.copyWith(isProcessingAction: true, clearActionError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();

      final log = LocationLog(
        timestamp: DateTime.now(),
        latitude: locationData.position.latitude,
        longitude: locationData.position.longitude,
        address: locationData.address,
        mileage: endMileage, // Can be null
        logType: LogType.END_TRIP,
        sessionId: state.currentSessionId, // Use session ID from state
        tripId:
            state.currentTripId, // Link to the corresponding pickup using state
        photoPath: photoPath, // Save photo path if provided
      );

      await _databaseService.insertLog(log);
      developer.log('End Trip Log inserted: ${log.toMap()}');

      // Update state
      state = state.copyWith(
        driverState: DriverState.enServiceRecherche, // Back to searching
        currentLocation: locationData, // Update location shown
        currentTripId: null, // Clear trip ID after completion
        isProcessingAction: false,
      );
      await _appStateService.saveTrackingState(state); // Save state
    } catch (e) {
      developer.log('Error ending trip: $e');
      state = state.copyWith(
          actionError: "Erreur Fin Course: ${e.toString()}",
          isProcessingAction: false);
    }
  }

  // Modified to accept nullable mileage and optional photoPath
  Future<void> endService({double? finalMileage, String? photoPath}) async {
    // Allow ending service from 'En Recherche' state, but not 'En Course'
    if (state.isProcessingAction || state.driverState == DriverState.enCourse)
      return;
    state = state.copyWith(isProcessingAction: true, clearActionError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();

      final log = LocationLog(
        timestamp: DateTime.now(),
        latitude: locationData.position.latitude,
        longitude: locationData.position.longitude,
        address: locationData.address,
        mileage: finalMileage, // Can be null
        logType: LogType.END_SESSION,
        sessionId: state.currentSessionId, // Belongs to the current session
        photoPath: photoPath, // Save photo path if provided
      );

      await _databaseService.insertLog(log);
      developer.log('End Session Log inserted: ${log.toMap()}');

      // Update state
      state = state.copyWith(
        driverState: DriverState.horsService,
        currentLocation: locationData, // Update location shown
        startTime: null, // Clear start time
        startMileage: null, // Clear start mileage
        currentSessionId: null, // End the session
        currentTripId: null, // Ensure trip ID is also cleared
        isProcessingAction: false,
      );
      await _appStateService.clearTrackingState(); // Clear saved state
    } catch (e) {
      developer.log('Error ending service: $e');
      state = state.copyWith(
          actionError: "Erreur Fin Service: ${e.toString()}",
          isProcessingAction: false);
    }
  }
}

/// Provider for the TrackingNotifier.
final trackingProvider =
    StateNotifierProvider<TrackingNotifier, TrackingState>((ref) {
  return TrackingNotifier(ref);
});
