import 'dart:async';
import 'dart:convert';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:vtc_geoloc_v0_0/core/models/location_log.dart';
import 'package:vtc_geoloc_v0_0/core/providers/service_providers.dart'; // To access DatabaseService
import 'dart:developer' as developer;

// Provider for the SyncService
final syncServiceProvider = Provider((ref) => SyncService(ref));

// Provider for connectivity status
final connectivityProvider = StreamProvider<List<ConnectivityResult>>((ref) {
  return Connectivity().onConnectivityChanged;
});

class SyncService {
  final Ref _ref;
  // TODO: Replace with your actual backend API endpoint
  final String _apiEndpoint = 'YOUR_BACKEND_API_ENDPOINT_HERE';
  Timer? _syncTimer;
  bool _isSyncing = false;

  SyncService(this._ref) {
    // Listen to connectivity changes to trigger sync automatically
    _ref.listen<AsyncValue<List<ConnectivityResult>>>(connectivityProvider,
        (previous, next) {
      final connectivityResult = next.value ?? [];
      if (connectivityResult.contains(ConnectivityResult.mobile) ||
          connectivityResult.contains(ConnectivityResult.wifi)) {
        developer.log('Connectivity detected. Triggering sync.');
        triggerSync();
      } else {
        developer.log('No connectivity. Sync paused.');
        _stopSyncTimer(); // Stop timer if connection is lost
      }
    });

    // Optional: Start periodic sync timer
    // _startPeriodicSync();
  }

  // --- Periodic Sync (Optional) ---
  void _startPeriodicSync({Duration interval = const Duration(minutes: 15)}) {
    developer.log('Starting periodic sync timer with interval: $interval');
    _syncTimer?.cancel(); // Cancel any existing timer
    _syncTimer = Timer.periodic(interval, (timer) {
      developer.log('Periodic sync triggered by timer.');
      triggerSync();
    });
  }

  void _stopSyncTimer() {
    developer.log('Stopping periodic sync timer.');
    _syncTimer?.cancel();
  }

  // --- Manual Sync Trigger ---
  Future<void> triggerSync() async {
    if (_isSyncing) {
      developer.log('Sync already in progress. Skipping trigger.');
      return;
    }

    final connectivityResult = await Connectivity().checkConnectivity();
    if (connectivityResult.contains(ConnectivityResult.none)) {
      developer.log('No internet connection. Sync aborted.');
      // Optionally show a user message
      return;
    }

    _isSyncing = true;
    developer.log('Starting data synchronization...');

    try {
      final dbService = _ref.read(databaseServiceProvider);
      final unsyncedLogs = await dbService.getUnsyncedLogs();

      if (unsyncedLogs.isEmpty) {
        developer.log('No unsynced logs found.');
        _isSyncing = false;
        return;
      }

      developer.log(
          'Found ${unsyncedLogs.length} unsynced logs. Attempting to send...');

      // Prepare data for API (convert logs to JSON)
      final List<Map<String, dynamic>> logsJson =
          unsyncedLogs.map((log) => log.toMap()).toList();
      final body = jsonEncode(
          {'logs': logsJson}); // Adjust payload structure as needed by your API

      // Send data to backend
      // TODO: Add proper error handling, headers (e.g., authentication)
      final response = await http.post(
        Uri.parse(_apiEndpoint),
        headers: {'Content-Type': 'application/json'},
        body: body,
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        // Success
        developer.log(
            'Logs successfully sent to backend. Status: ${response.statusCode}');
        final List<int> syncedLogIds =
            unsyncedLogs.map((log) => log.id!).toList();
        await dbService.markLogsAsSynced(syncedLogIds);
        developer.log('${syncedLogIds.length} logs marked as synced locally.');
      } else {
        // Handle API error
        developer.log(
            'Error sending logs to backend. Status: ${response.statusCode}, Body: ${response.body}');
        // TODO: Implement retry logic or specific error handling based on status code
      }
    } catch (e) {
      developer.log('Error during synchronization: $e');
      // Handle general errors (network issues, parsing errors, etc.)
    } finally {
      _isSyncing = false;
      developer.log('Synchronization process finished.');
    }
  }

  // Dispose timer when service is no longer needed (e.g., app close)
  void dispose() {
    _stopSyncTimer();
  }
}
