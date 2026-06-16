import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart';
import 'package:vtc_geoloc_v0_0/core/services/database_service.dart';
import 'package:vtc_geoloc_v0_0/core/services/location_service.dart';
import '../state/tracking_state.dart';
import 'dart:developer' as developer;

// Re-import or define DriverState if not accessible globally
import '../screens/tracking_screen.dart' show DriverState;

class TrackingNotifier extends StateNotifier<TrackingState> {
  final Ref _ref;
  final LocationService _locationService;
  final DatabaseService _databaseService;

  // Keep track of the current session ID (example)
  String? _currentSessionId;
  // Keep track of the current trip ID (example)
  String? _currentTripId;

  TrackingNotifier(this._ref)
      : _locationService = _ref.read(locationServiceProvider),
        _databaseService = _ref.read(databaseServiceProvider),
        super(const TrackingState()); // Initial state

  // --- Methods to interact with state ---

  Future<void> fetchInitialLocation() async {
    if (state.isLoadingLocation) return;
    state = state.copyWith(isLoadingLocation: true, clearLocationError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();
      state = state.copyWith(
          currentLocation: locationData, isLoadingLocation: false);
      developer.log('Initial location fetched: ${locationData.address}');
    } catch (e) {
      developer.log('Error fetching initial location: $e');
      state = state.copyWith(
        locationError: "Erreur localisation: ${e.toString()}",
        isLoadingLocation: false,
      );
    }
  }

  Future<void> refreshLocation() async {
    // Re-use fetchInitialLocation logic for refresh
    await fetchInitialLocation();
  }

  // --- Actions corresponding to UI buttons ---

  Future<void> startService(double initialMileage) async {
    if (state.isProcessingAction) return;
    state = state.copyWith(isProcessingAction: true, clearActionError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();
      _currentSessionId =
          DateTime.now().millisecondsSinceEpoch.toString(); // Simple session ID

      final log = LocationLog(
        timestamp: DateTime.now(),
        latitude: locationData.position.latitude,
        longitude: locationData.position.longitude,
        address: locationData.address,
        mileage: initialMileage,
        logType: LogType.START_SESSION,
        sessionId: _currentSessionId,
      );

      await _databaseService.insertLog(log);
      developer.log('Start Service Log inserted: ${log.toMap()}');

      // Update state AFTER successful operation
      state = state.copyWith(
          driverState: DriverState.enServiceRecherche,
          currentLocation: locationData, // Update location shown
          startTime:
              "${log.timestamp.hour}:${log.timestamp.minute.toString().padLeft(2, '0')}",
          startMileage:
              "${initialMileage.toStringAsFixed(0)} km", // Format mileage
          isProcessingAction: false);
    } catch (e) {
      developer.log('Error starting service: $e');
      state = state.copyWith(
          actionError: "Erreur Démarrage: ${e.toString()}",
          isProcessingAction: false);
    }
  }

  Future<void> foundClient(double pickupMileage) async {
    if (state.isProcessingAction ||
        state.driverState != DriverState.enServiceRecherche) return;
    state = state.copyWith(isProcessingAction: true, clearActionError: true);
    try {
      final locationData = await _locationService.getCurrentLocationData();
      _currentTripId =
          DateTime.now().millisecondsSinceEpoch.toString(); // Simple trip ID

      final log = LocationLog(
        timestamp: DateTime.now(),
        latitude: locationData.position.latitude,
        longitude: locationData.position.longitude,
        address: locationData.address,
        mileage: pickupMileage,
        logType: LogType.PRE_PICKUP,
        sessionId: _currentSessionId,
        tripId: _currentTripId,
      );

      await _databaseService.insertLog(log);
      developer.log('Pre-Pickup Log inserted: ${log.toMap()}');

      // Update state
      state = state.copyWith(
          driverState: DriverState.enCourse,
          currentLocation: locationData, // Update location shown
          isProcessingAction: false);
    } catch (e) {
      developer.log('Error processing found client: $e');
      state = state.copyWith(
          actionError: "Erreur Prise en Charge: ${e.toString()}",
          isProcessingAction: false);
    }
  }

  Future<void> endTrip(double endMileage) async {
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
        mileage: endMileage,
        logType: LogType.END_TRIP,
        sessionId: _currentSessionId,
        tripId: _currentTripId, // Link to the corresponding pickup
      );

      await _databaseService.insertLog(log);
      developer.log('End Trip Log inserted: ${log.toMap()}');

      _currentTripId = null; // Clear trip ID after completion

      // Update state
      state = state.copyWith(
          driverState: DriverState.enServiceRecherche, // Back to searching
          currentLocation: locationData, // Update location shown
          isProcessingAction: false);
    } catch (e) {
      developer.log('Error ending trip: $e');
      state = state.copyWith(
          actionError: "Erreur Fin Course: ${e.toString()}",
          isProcessingAction: false);
    }
  }

  Future<void> endService(double finalMileage) async {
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
        mileage: finalMileage,
        logType: LogType.END_SESSION,
        sessionId: _currentSessionId, // Belongs to the current session
      );

      await _databaseService.insertLog(log);
      developer.log('End Session Log inserted: ${log.toMap()}');

      _currentSessionId = null; // End the session

      // Update state
      state = state.copyWith(
          driverState: DriverState.horsService,
          currentLocation: locationData, // Update location shown
          startTime: null, // Clear session info
          startMileage: null,
          isProcessingAction: false);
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
